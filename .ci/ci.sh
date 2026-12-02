#!/usr/bin/env bash

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Tool versions installed by the install_* functions below.
YARN_VERSION="1.22.22"
SHFMT_VERSION="3.14.1"
SHELLCHECK_VERSION="0.11.0"
PRETTIER_VERSION="3.10.1"
MARKDOWNLINT_CLI_VERSION="0.50.1"
YAMLLINT_VERSION="1.38.0"

BIN_DIR="/usr/local/bin"

# Set by the test scripts that source this file; falls back for direct use,
# since ci.sh is always sourced first by make.sh.
REPO_ROOT="${REPO_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

# The plugin's shell scripts carry no .sh extension, so we list them
# explicitly instead of using find.
SHELL_SCRIPTS=(
    "${REPO_ROOT}/bin/install"
    "${REPO_ROOT}/bin/download"
    "${REPO_ROOT}/bin/help"
    "${REPO_ROOT}/bin/list-all"
    "${REPO_ROOT}/lib/utils.sh"
    "${REPO_ROOT}"/.ci/*.sh
)

## Checks

function deps_check() {
    local missing=()

    if [ -z "$(command -v yarn)" ]; then
        missing+=("yarn (npm install -g yarn)")
    fi
    if [ ! -x "./node_modules/.bin/prettier" ] && [ -z "$(command -v prettier)" ]; then
        missing+=("prettier (yarn add --dev prettier@${PRETTIER_VERSION} or npm install -g prettier@${PRETTIER_VERSION})")
    fi
    if [ ! -x "./node_modules/.bin/markdownlint" ] && [ -z "$(command -v markdownlint)" ]; then
        missing+=("markdownlint (yarn add --dev markdownlint-cli@${MARKDOWNLINT_CLI_VERSION} or npm install -g markdownlint-cli@${MARKDOWNLINT_CLI_VERSION})")
    fi
    if [ -z "$(command -v shfmt)" ]; then
        missing+=("shfmt (make init_all, or install from https://github.com/mvdan/sh/releases)")
    fi
    if [ -z "$(command -v shellcheck)" ]; then
        missing+=("shellcheck (make init_all, or install from https://github.com/koalaman/shellcheck/releases)")
    fi
    if [ -z "$(command -v yamllint)" ]; then
        missing+=("yamllint (make init_all, or pip3 install --user yamllint==${YAMLLINT_VERSION})")
    fi

    if [ "${#missing[@]}" -gt 0 ]; then
        echo >&2 "Missing dependencies:"
        local dep
        for dep in "${missing[@]}"; do
            echo >&2 "  - ${dep}"
        done
        echo >&2 "Run 'make init_all' to install them, then retry."
        exit 1
    fi
}

## Tests

# Prerequisite guard shared by every test script that drives a real asdf
# installation (list-all.sh, download-many.sh).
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

function asdf_deps_check() {
    if ! command -v asdf >/dev/null 2>&1; then
        echo >&2 "Missing dependency: asdf (required for the list-all test;"
        echo >&2 "see https://asdf-vm.com/guide/getting-started.html)"
        exit 1
    fi
}

## Installers (called by the Makefile's init_* targets)

function install_yarn() {
    if [ -z "$(command -v yarn)" ]; then
        npm install -g "yarn@${YARN_VERSION}"
    fi
}

function install_prettier() {
    if [ -z "$(command -v yarn)" ]; then
        echo >&2 "yarn is not installed. Install yarn first, e.g.:"
        echo >&2 "  npm install -g yarn@${YARN_VERSION}"
        echo >&2 "or run 'make init_yarn', then retry."
        exit 1
    fi
    yarn add --dev "prettier@${PRETTIER_VERSION}"
}

function install_markdownlint() {
    if [ -z "$(command -v yarn)" ]; then
        echo >&2 "yarn is not installed. Install yarn first, e.g.:"
        echo >&2 "  npm install -g yarn@${YARN_VERSION}"
        echo >&2 "or run 'make init_yarn', then retry."
        exit 1
    fi
    yarn add --dev "markdownlint-cli@${MARKDOWNLINT_CLI_VERSION}"
}

function install_yamllint() {
    if [ -z "$(command -v pip3)" ]; then
        echo >&2 "pip3 is not installed. yamllint is a Python package and needs pip3."
        echo >&2 "Install Python 3 and pip3 (e.g. via your OS package manager), then retry."
        exit 1
    fi
    pip3 install --user "yamllint==${YAMLLINT_VERSION}"
}

function install_shfmt() {
    local version="${1:-${SHFMT_VERSION}}"
    local os arch
    os="$(uname | tr '[:upper:]' '[:lower:]')"
    arch="$(uname -m)"
    case "${arch}" in
    x86_64) arch="amd64" ;;
    aarch64 | arm64) arch="arm64" ;;
    *)
        echo "unsupported architecture: ${arch}" >&2
        return 1
        ;;
    esac
    curl -fsSL -o "${BIN_DIR}/shfmt" \
        "https://github.com/mvdan/sh/releases/download/v${version}/shfmt_v${version}_${os}_${arch}"
    chmod +x "${BIN_DIR}/shfmt"
}

function install_shellcheck() {
    local version="${1:-${SHELLCHECK_VERSION}}"
    local os arch
    os="$(uname | tr '[:upper:]' '[:lower:]')"
    arch="$(uname -m)"
    case "${arch}" in
    x86_64) arch="x86_64" ;;
    aarch64 | arm64) arch="aarch64" ;;
    *)
        echo "unsupported architecture: ${arch}" >&2
        return 1
        ;;
    esac
    local tarball="shellcheck-v${version}.${os}.${arch}.tar.xz"
    curl -fsSL -o "/tmp/${tarball}" \
        "https://github.com/koalaman/shellcheck/releases/download/v${version}/${tarball}"
    tar -xJf "/tmp/${tarball}" -C /tmp
    mv "/tmp/shellcheck-v${version}/shellcheck" "${BIN_DIR}/shellcheck"
    rm -rf "/tmp/${tarball}" "/tmp/shellcheck-v${version}"
    chmod +x "${BIN_DIR}/shellcheck"
}

## Formatters

# Prefer the local dev dependency; fall back to a global install.
function prettier_cmd() {
    if [ -x "./node_modules/.bin/prettier" ]; then
        ./node_modules/.bin/prettier "${@}"
    else
        prettier "${@}"
    fi
}

# Prefer the local dev dependency; fall back to a global install.
function markdownlint_cmd() {
    if [ -x "./node_modules/.bin/markdownlint" ]; then
        ./node_modules/.bin/markdownlint "${@}"
    else
        markdownlint "${@}"
    fi
}

function format_yaml() {
    prettier_cmd --write ./**/*.y*ml
}

function format_markdown() {
    prettier_cmd --write ./**/*.md
}

function format_shell() {
    shfmt -i 4 -l -w "${SHELL_SCRIPTS[@]}"
}

## Linters

function lint_yaml() {
    prettier_cmd --check ./**/*.y*ml &&
        yamllint --strict "${REPO_ROOT}"
}

function lint_shell() {
    shellcheck -x "${SHELL_SCRIPTS[@]}"
}

function lint_shfmt() {
    shfmt -i 4 -l "${SHELL_SCRIPTS[@]}"
}

function lint_markdown() {
    markdownlint_cmd ./**/*.md
}
