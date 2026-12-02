#!/usr/bin/env bash
# shellcheck disable=SC2034

# Shared helpers for the asdf-gonzo plugin.
# Every bin/* script sources this file.

GH_REPO="control-theory/gonzo"
GH_API="https://api.github.com/repos/${GH_REPO}"

function fail() {
    echo >&2 "asdf-gonzo: ${*}"
    exit 1
}

# GitHub API wrapper. Honors ASDF_GONZO_GITHUB_TOKEN or GITHUB_TOKEN
# to avoid anonymous rate limiting (60 req/h per IP).
function gh_api() {
    local token="${ASDF_GONZO_GITHUB_TOKEN:-${GITHUB_TOKEN:-}}"
    if [ -n "${token}" ]; then
        curl -fsSL -H "Authorization: Bearer ${token}" "$@"
    else
        curl -fsSL "$@"
    fi
}

# Print "<os> <arch>" on one line, matching goreleaser's {{ .Os }}/{{ .Arch }}:
# linux | darwin, amd64 | arm64.
function detect_platform() {
    case "$(uname -s)" in
    Linux*) os="linux" ;;
    Darwin*) os="darwin" ;;
    *) fail "unsupported operating system: $(uname -s)" ;;
    esac

    case "$(uname -m)" in
    x86_64 | amd64) arch="amd64" ;;
    aarch64 | arm64) arch="arm64" ;;
    *) fail "unsupported CPU architecture: $(uname -m)" ;;
    esac

    echo "${os} ${arch}"
}

# Portable sha256 across GNU coreutils and macOS.
function sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "${1}" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "${1}" | awk '{print $1}'
    else
        fail "neither sha256sum nor shasum is available; cannot verify checksums"
    fi
}

# Extract all asset download URLs from a release JSON blob on stdin.
function asset_urls_from_json() {
    grep -o '"browser_download_url": *"[^"]*"' | cut -d '"' -f4
}
