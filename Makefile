SHELL := /bin/bash

MAKE_FLAGS := --no-print-directory --output-sync
EXEC := .ci/make.sh

.PHONY: \
	init_all \
	format_all \
	lint_all \
	test_list_all \
	test_download_many \
	test_install_many

## Internal bootstrap commands (invoked by init_all)

_init_yarn_cmd:
	@if [ -z "$$(command -v yarn)" ]; then $(EXEC) install_yarn; fi

_init_prettier_cmd:
	@if [ -z "$$(command -v ./node_modules/.bin/prettier)" ]; then $(EXEC) install_prettier; fi

_init_markdownlint_cmd:
	@if [ -z "$$(command -v ./node_modules/.bin/markdownlint)" ]; then $(EXEC) install_markdownlint; fi

_init_shfmt_cmd:
	@if [ -z "$$(command -v shfmt)" ]; then sudo $(EXEC) install_shfmt; fi

_init_shellcheck_cmd:
	@if [ -z "$$(command -v shellcheck)" ]; then sudo $(EXEC) install_shellcheck; fi

_init_yamllint_cmd:
	@if [ -z "$$(command -v yamllint)" ]; then $(EXEC) install_yamllint; fi

## Public targets

init_all:
	@$(MAKE) $(MAKE_FLAGS) _init_yarn_cmd
	@$(MAKE) $(MAKE_FLAGS) _init_prettier_cmd
	@$(MAKE) $(MAKE_FLAGS) _init_markdownlint_cmd
	@$(MAKE) $(MAKE_FLAGS) _init_shfmt_cmd
	@$(MAKE) $(MAKE_FLAGS) _init_shellcheck_cmd
	@$(MAKE) $(MAKE_FLAGS) _init_yamllint_cmd

format_all:
	@$(EXEC) deps_check
	@$(EXEC) format_yaml
	@$(EXEC) format_shell
	@$(EXEC) format_markdown

lint_all:
	@$(EXEC) deps_check
	@$(EXEC) lint_yaml
	@$(EXEC) lint_shell
	@$(EXEC) lint_shfmt
	@$(EXEC) lint_markdown

test_list_all:
	@$(EXEC) asdf_deps_check
	@$(EXEC) test_list_all

test_download_many:
	@$(EXEC) asdf_deps_check
	@$(EXEC) test_download_many

test_install_many:
	@$(EXEC) asdf_deps_check
	@$(EXEC) test_install_many
