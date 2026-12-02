#!/usr/bin/env bash
#
# Gathers every published gonzo release, selects the 5 most recent ones plus
# 5 more spread evenly across the remaining older releases, downloads each
# into a temp dir via the plugin's own download script, and validates that
# what landed on disk matches the expectation.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${REPO_ROOT}/.ci/ci.sh"

TOP_COUNT=5
SPREAD_COUNT=5

function register_plugin_and_gather_releases() {
    local versions_file="$1"
    # Start from a clean slate so re-runs are deterministic.
    asdf plugin remove gonzo >/dev/null 2>&1 || true
    asdf plugin add gonzo "${REPO_ROOT}"
    # asdf >= 0.16 uses the unhyphenated form; "list-all" was removed.
    asdf list all gonzo >"${versions_file}"
}

# Picks top 5 releases and 5 more spread out after that
function select_releases_for_download() {
    local versions_file="$1"
    local -n selected="$2"

    local versions=()
    # Guard against blank lines in the list-all output (they become empty
    # array elements and would otherwise be "downloaded" as a blank version).
    readarray -t versions < <(grep -v '^[[:space:]]*$' "${versions_file}")
    local total="${#versions[@]}"

    if [ "${total}" -eq 0 ]; then
        echo >&2 "list-all returned no versions; nothing to download"
        return 1
    fi

    local k
    for ((k = 0; k < TOP_COUNT && k < total; k++)); do
        selected+=("${versions[total - 1 - k]}")
    done

    local remaining=$((total > TOP_COUNT ? total - TOP_COUNT : 0))
    local idx
    for ((k = SPREAD_COUNT - 1; k >= 0 && k < remaining; k--)); do
        idx=$(((2 * k + 1) * remaining / (2 * SPREAD_COUNT)))
        selected+=("${versions[idx]}")
    done

    local cleaned=()
    local release
    for release in "${selected[@]}"; do
        [ -n "${release}" ] && cleaned+=("${release}")
    done
    selected=("${cleaned[@]:-}")

    echo "Selected ${#selected[@]} of ${total} releases: ${selected[*]}"
}

function download_release() {
    local version="$1"
    local downloads_root="$2"

    echo "Downloading gonzo ${version} ..."
    ASDF_DOWNLOAD_PATH="${downloads_root}/${version}" \
        ASDF_INSTALL_VERSION="${version}" \
        "${REPO_ROOT}/bin/download"
}

function download_many() {
    local downloads_root="$1"
    local -n releases="$2"

    mkdir -p "${downloads_root}"
    local failures=()
    local version
    for version in "${releases[@]}"; do
        if ! download_release "${version}" "${downloads_root}"; then
            failures+=("download failed for v${version}")
        fi
    done

    if [ "${#failures[@]}" -gt 0 ]; then
        echo >&2 "download_many had ${#failures[@]} failure(s):"
        local failure
        for failure in "${failures[@]}"; do
            echo >&2 "  - ${failure}"
        done
        return 1
    fi
    echo "download_many OK: ${#releases[@]} releases downloaded"
}

function validate_downloaded_release() {
    local download_dir="$1"

    if [ ! -d "${download_dir}" ]; then
        echo "expected download directory ${download_dir} does not exist" >&2
        return 1
    fi
    local binary
    binary="$(find "${download_dir}" -type f -name gonzo -perm -u+x | head -n1)"
    if [ -z "${binary}" ]; then
        echo "no executable gonzo binary in ${download_dir}" >&2
        return 1
    fi
}

function validate_download_many() {
    local downloads_root="$1"
    shift
    local expected=("$@")

    if [ ! -d "${downloads_root}" ]; then
        echo >&2 "validate_download_many: downloads directory ${downloads_root} is missing"
        return 1
    fi

    local failures=()
    local version
    for version in "${expected[@]}"; do
        if ! validate_downloaded_release "${downloads_root}/${version}"; then
            failures+=("v${version}: expected release not downloaded correctly")
        fi
    done

    local actual=()
    readarray -t actual < <(
        find "${downloads_root}" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V
    )
    if [ "${#actual[@]}" -ne "${#expected[@]}" ]; then
        failures+=("downloaded ${#actual[@]} release(s) (${actual[*]}) but expected ${#expected[@]}")
    fi

    if [ "${#failures[@]}" -gt 0 ]; then
        echo >&2 "validate_download_many FAILED:"
        local failure
        for failure in "${failures[@]}"; do
            echo >&2 "  - ${failure}"
        done
        return 1
    fi
    echo "validate_download_many OK: all ${#expected[@]} expected releases downloaded and verified"
}

function test_download_many() {
    local test_download_many_dir
    test_download_many_dir="$(mktemp --directory)"
    local versions_file="${test_download_many_dir}/versions.txt"
    local downloads_root="${test_download_many_dir}/downloads"

    pushd "${test_download_many_dir}" || exit 1
    ensure_asdf
    register_plugin_and_gather_releases "${versions_file}"
    # Declared before the nameref-based select fills it (shellcheck SC2154).
    local selected_releases=()
    select_releases_for_download "${versions_file}" selected_releases
    download_many "${downloads_root}" selected_releases
    validate_download_many "${downloads_root}" "${selected_releases[@]}"

    if [[ -d "${test_download_many_dir}" ]]; then
        echo "Cleaning up ${test_download_many_dir}"
        rm -rf "${test_download_many_dir}"
    fi
}
