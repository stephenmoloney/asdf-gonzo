#!/usr/bin/env bash
#
# Reuses the download-many plumbing: gathers every published gonzo release,
# selects the 5 most recent ones plus 5 more spread evenly across the older
# releases, downloads each into a temp dir, then installs the gonzo binary
# from every download into its own install dir via the plugin's own install
# script, and validates that each installed binary resolves via PATH and runs.
# NOTE: functions from download-many.sh are reused. DRY.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
source "${REPO_ROOT}/.ci/download-many.sh"

function install_release() {
    local version="$1"
    local downloads_root="$2"
    local install_root="$3"

    echo "Installing gonzo ${version} ..."
    ASDF_DOWNLOAD_PATH="${downloads_root}/${version}" \
        ASDF_INSTALL_VERSION="${version}" \
        ASDF_INSTALL_PATH="${install_root}/${version}/" \
        "${REPO_ROOT}/bin/install"
}

function install_many() {
    local downloads_root="$1"
    local install_root="$2"
    local -n releases="$3"
    local failures=()
    local version

    mkdir -p "${install_root}"
    for version in "${releases[@]}"; do
        if ! install_release "${version}" "${downloads_root}" "${install_root}"; then
            failures+=("install failed for v${version}")
        fi
    done

    if [ "${#failures[@]}" -gt 0 ]; then
        echo >&2 "install_many had ${#failures[@]} failure(s):"
        local failure
        for failure in "${failures[@]}"; do
            echo >&2 "  - ${failure}"
        done
        return 1
    fi
    echo "install_many OK: ${#releases[@]} releases installed"
}

function validate_installed_release() {
    local install_dir="$1"
    local bin_dir="${install_dir}/bin"

    (
        PATH="${bin_dir}:${PATH}"
        export PATH

        local resolved
        if ! resolved="$(command -v gonzo 2>/dev/null)"; then
            echo "command -v gonzo found nothing with ${bin_dir} on PATH" >&2
            exit 1
        fi
        if [[ "${resolved}" != "${bin_dir}/"* ]]; then
            echo "command -v gonzo resolved to ${resolved}, outside ${bin_dir}" >&2
            exit 1
        fi
        if ! "${resolved}" --version >/dev/null 2>&1; then
            echo "installed binary at ${resolved} failed to run --version" >&2
            exit 1
        fi
    )
}

function validate_install_many() {
    local install_root="$1"
    shift
    local expected=("$@")
    local failures=()
    local version

    if [ ! -d "${install_root}" ]; then
        echo >&2 "validate_install_many: install directory ${install_root} is missing"
        return 1
    fi

    for version in "${expected[@]}"; do
        if ! validate_installed_release "${install_root}/${version}"; then
            failures+=("v${version}: binary not installed correctly")
        fi
    done

    if [ "${#failures[@]}" -gt 0 ]; then
        echo >&2 "validate_install_many FAILED:"
        local failure
        for failure in "${failures[@]}"; do
            echo >&2 "  - ${failure}"
        done
        return 1
    fi
    echo "validate_install_many OK: all ${#expected[@]} expected releases installed and verified"
}

function test_install_many() {
    local test_install_many_dir
    test_install_many_dir="$(mktemp --directory)"
    local versions_file="${test_install_many_dir}/versions.txt"
    local downloads_root="${test_install_many_dir}/downloads"
    local install_root="${test_install_many_dir}/installs"
    local selected_releases=()

    pushd "${test_install_many_dir}" || exit 1
    ensure_asdf
    register_plugin_and_gather_releases "${versions_file}"
    select_releases_for_download "${versions_file}" selected_releases
    download_many "${downloads_root}" selected_releases
    install_many "${downloads_root}" "${install_root}" selected_releases
    validate_install_many "${install_root}" "${selected_releases[@]}"

    if [[ -d "${test_install_many_dir}" ]]; then
        echo "Cleaning up ${test_install_many_dir}"
        rm -rf "${test_install_many_dir}"
    fi
}
