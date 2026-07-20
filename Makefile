.DEFAULT_GOAL := help

SHELL := /bin/bash
BASH_FILES := install.sh bootstrap.sh uninstall.sh bin/developer-bootstrap $(wildcard lib/*.sh) $(wildcard scripts/*.sh) $(wildcard examples/plugins/*/modules/*/*.sh)

.PHONY: help lint format test smoke-test check install dry-run report release-check sbom

help: ## Show available targets without installing anything
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z_-]+:.*## / {printf "%-14s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

lint: ## Run ShellCheck, shfmt check, markdownlint, and yamllint
	shellcheck $(BASH_FILES) tests/*.bash tests/unit/*.bats tests/integration/*.bats
	shfmt -d -i 2 -ci $(BASH_FILES) tests/*.bash tests/unit/*.bats tests/integration/*.bats
	markdownlint-cli2 "**/*.md" "#bootstrap-report.md"
	yamllint .github .yamllint.yml

format: ## Format Bash sources
	shfmt -w -i 2 -ci $(BASH_FILES) tests/*.bash tests/unit/*.bats tests/integration/*.bats

test: ## Run Bats unit and integration tests
	bats tests/unit tests/integration

smoke-test: ## Run host-safe syntax, help, and dry-run checks
	bash -n $(BASH_FILES)
	./install.sh --help >/dev/null
	./install.sh --dry-run --non-interactive --profile full >/dev/null
	bin/developer-bootstrap plan --profile full --non-interactive >/dev/null
	bin/developer-bootstrap plan docker python node --non-interactive >/dev/null
	./uninstall.sh --dry-run --all >/dev/null
	@sbom_file="$$(mktemp --suffix=.spdx.json)"; trap 'rm -f "$$sbom_file"' EXIT; ./scripts/generate-sbom.sh "$$sbom_file" >/dev/null; python3 -m json.tool "$$sbom_file" >/dev/null

check: lint test smoke-test ## Run every local quality gate

install: ## Install the developer profile
	./install.sh --profile developer

dry-run: ## Preview the full profile
	./install.sh --dry-run --non-interactive --profile full

report: ## Generate the local report
	bin/developer-bootstrap report

release-check: ## Validate the current release tag and changelog
	./scripts/validate-release.sh "$${GITHUB_REF_NAME:?set GITHUB_REF_NAME to vMAJOR.MINOR.PATCH}"

sbom: ## Generate a local SPDX software bill of materials
	./scripts/generate-sbom.sh
