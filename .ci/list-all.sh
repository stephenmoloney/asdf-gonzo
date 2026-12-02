#!/usr/bin/env bash
#
# Environment-agnostic test of the plugin's list-all path.
# Requires an existing asdf installation as a prerequisite.
# Registers this plugin and validates the version output
# against a pinned version.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Version used for validation; override with e.g. SAMPLE_VERSION=0.9.9.
SAMPLE_VERSION="${SAMPLE_VERSION:-0.4.1}"

function ensure_asdf() {
    if ! command -v asdf >/dev/null 2>&1; then
        echo >&2 "asdf is not installed. It is required as a prerequisite for this test."
        echo >&2 "Install asdf first (see https://asdf-vm.com/guide/getting-started.html),"
        echo >&2 "e.g. 'git clone https://github.com/asdf-vm/asdf.git ~/.asdf --branch v0.20.2'"
        echo >&2 "and ensure asdf is on your PATH, then retry."
        exit 1
    fi
    echo "Using asdf: $(command -v asdf)"
}

function register_plugin_and_run_list_all() {
    local versions_file="$1"
    # Start from a clean slate so re-runs are deterministic.
    asdf plugin remove gonzo >/dev/null 2>&1 || true
    asdf plugin add gonzo "${REPO_ROOT}"
    # asdf >= 0.16 uses the unhyphenated form; "list-all" was removed.
    asdf list all gonzo | tee "${versions_file}"
}

function validate_list_all_output() {
    local versions_file="$1"
    local versions=()
    readarray -t versions <"${versions_file}"

    if [ "${#versions[@]}" -eq 0 ]; then
        echo "list-all returned no versions" >&2
        return 1
    fi
    if ! grep -qx "${SAMPLE_VERSION}" "${versions_file}"; then
        echo "list-all does not include sample version ${SAMPLE_VERSION}" >&2
        return 1
    fi
    echo "list-all OK: ${#versions[@]} versions"
}

function test_list_all() {
    local test_list_all_dir
    test_list_all_dir="$(mktemp --directory)"
    local versions_file="${test_list_all_dir}/versions.txt"

    pushd "${test_list_all_dir}" || exit 1
    ensure_asdf
    register_plugin_and_run_list_all "${versions_file}"
    validate_list_all_output "${versions_file}"

    if [[ -d "${test_list_all_dir}" ]]; then
        echo "Cleaning up ${test_list_all_dir}"
        rm -rf "${test_list_all_dir}"
    fi
}
