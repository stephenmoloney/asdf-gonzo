# asdf-gonzo

![License: MIT](https://img.shields.io/badge/license-MIT-blue)
[![List test](https://github.com/stephenmoloney/asdf-gonzo/actions/workflows/list-all.yml/badge.svg)](https://github.com/stephenmoloney/asdf-gonzo/actions/workflows/list-all.yml)
[![Download test](https://github.com/stephenmoloney/asdf-gonzo/actions/workflows/download-many.yml/badge.svg)](https://github.com/stephenmoloney/asdf-gonzo/actions/workflows/download-many.yml)
[![Install test](https://github.com/stephenmoloney/asdf-gonzo/actions/workflows/install-many.yml/badge.svg)](https://github.com/stephenmoloney/asdf-gonzo/actions/workflows/install-many.yml)

[Gonzo](https://github.com/control-theory/gonzo) — the Go-based TUI log
analysis tool — plugin for the [asdf version manager](https://asdf-vm.com).

Installs the prebuilt goreleaser binaries from GitHub Releases.
No Go toolchain, no npm.

## Repository layout

```text
asdf-gonzo/
├── bin/
│   ├── download        # fetches the release asset + checksum, verifies, extracts
│   ├── install         # places the binary into the asdf install dir
│   ├── list-all        # lists every published release version
│   └── help            # asdf help gonzo
├── lib/
│   └── utils.sh        # shared helpers: platform detection, API access, fail()
├── .ci/
│   ├── ci.sh           # format_/lint_/install_ functions (dispatched via make.sh)
│   ├── make.sh         # sourcing wrapper: sources ci.sh and runs the given action
│   ├── list-all.sh     # test_list_all: registers the plugin via asdf and validates list-all output
│   ├── download-many.sh # test_download_many: downloads the top 5 releases + 5 evenly spread older ones
│   └── install-many.sh  # test_install_many: installs those releases and validates the binaries via PATH
├── .github/
│   └── workflows/
│       ├── lint.yml          # make init_all && make lint_all
│       ├── list-all.yml      # asdf-based list-all test (SAMPLE_VERSION validation)
│       ├── download-many.yml # weekly download-many test across many releases
│       └── install-many.yml  # weekly install-many test across many releases
├── .tool-versions
├── Makefile             # dev tasks: init_all / format_all / lint_all / test_list_all / test_download_many / test_install_many
├── LICENSE              # MIT
└── README.md
```

## Install

```bash
VERSION=0.4.3
asdf plugin add gonzo https://github.com/stephenmoloney/asdf-gonzo.git
asdf install gonzo "${VERSION}"
asdf set -u gonzo "${VERSION}"
```

## Requirements

- `curl`, `tar`, and either `sha256sum` (GNU coreutils) or `shasum` (macOS)
- bash — bundled on Linux and macOS

## Supported platforms

Linux and macOS on amd64 and arm64, matching Gonzo's upstream release targets.

## How it works

| Script         | What it does                                                                                          |
| -------------- | ----------------------------------------------------------------------------------------------------- |
| `bin/list-all` | Paginates the GitHub Releases API; prints versions without the `v` prefix, sorted numerically         |
| `bin/download` | Resolves the `<os>/<arch>` tarball via the API, verifies its sha256 against `checksums.txt`, extracts |
| `bin/install`  | Copies the binary into the asdf install dir and smoke-tests it with `--version`                       |

## Environment variables

| Variable                  | Purpose                         |
| ------------------------- | ------------------------------- |
| `ASDF_GONZO_GITHUB_TOKEN` | GitHub API token, honored first |
| `GITHUB_TOKEN`            | Fallback token, honored second  |

Without a token you're limited to the anonymous 60-requests-per-hour GitHub
rate limit, this will probably not be needed except for CI systems.

## Testing changes locally

```bash
pushd "$(mktemp --directory)"

asdf plugin add gonzo ./            # install from a checkout
asdf install gonzo 0.4.3
asdf set gonzo 0.4.3                # pin for this directory (asdf 0.17+)
gonzo --version

popd
```

## Development tasks (Makefile)

| Target                    | What it does                                                                                             |
| ------------------------- | -------------------------------------------------------------------------------------------------------- |
| `make init_all`           | Bootstraps dev dependencies: yarn, prettier, markdownlint, shfmt, shellcheck (guarded, idempotent)       |
| `make format_all`         | Runs bootstrap first, then formats YAML (`prettier`), shell (`shfmt`), and Markdown (`prettier`)         |
| `make lint_all`           | Runs bootstrap first, then lints YAML (`prettier`), shell (`shellcheck`), and Markdown (`markdownlint`)  |
| `make test_list_all`      | Registers this plugin with a local asdf and validates that `asdf list-all gonzo` works                   |
| `make test_download_many` | Downloads the top 5 releases plus 5 evenly spread older ones into a temp dir and validates the downloads |
| `make test_install_many`  | Installs those releases via `bin/install` and validates each binary resolves via PATH and runs           |

Requirements: `yarn` (via npm) for the prettier/markdownlint targets; `asdf` on
your `PATH` for `test_list_all` (the test refuses to run without it and prints
install instructions).

## License

MIT — see [LICENSE](LICENSE).

As of December 2026, Gonzo itself is MIT-licensed (see the
[Gonzo license](https://github.com/control-theory/gonzo/blob/main/LICENSE)).
This plugin only packages Gonzo's binaries and imposes no additional terms.
