# Single entry point for local development and CI. `make qa` is exactly what CI runs.
# mk/common.mk and mk/swift.mk are shared with other repositories: frip manages them, don't edit them here.

APP := Luthor
SWIFT_PATHS := Package.swift Sources Tests App
# Lowest line coverage of Sources/ that `make test-cov` (and so CI) accepts, in percent.
COVERAGE_MIN := 90
TERRAFORM ?= terraform

include mk/common.mk
include mk/swift.mk

.PHONY: architecture pins specs test-scripts test-unit test-acceptance bench test-linux hooks infra infra-token

# Added to the shared targets.
setup: hooks
lint: architecture pins specs
qa: test-scripts test-hooks app

# Architecture rules (domain purity, layer boundaries) and docs/code-map.md, checked by script.
architecture: ## domain purity, layer boundaries and docs/code-map.md
	scripts/check-architecture.sh

# Everything a build downloads or runs is pinned (Actions by SHA, container digest, SwiftLint checksum, Xcode).
pins: ## check the build's dependencies are pinned (Actions, container, SwiftLint, Xcode, Dependabot)
	scripts/check-pins.sh

# Every scenario in openspec/specs has a test that names it, and every such name is a scenario. Needs node and the
# `openspec` command (npm install -g @fission-ai/openspec); CI installs the version it pins.
specs: ## every OpenSpec scenario has a test, and every test's scenario exists (needs openspec)
	node scripts/check-specs.mjs

test-scripts: ## the tests of the scripts in scripts/
	scripts/test-check-conventional-commit.sh
	scripts/test-check-coverage.sh
	scripts/test-coverage-report.sh
	scripts/test-next-version.sh
	scripts/test-app-version.sh
	scripts/test-check-version-tag.sh
	scripts/test-latest-version-tag.sh
	scripts/test-describe-version.sh
	scripts/test-check-architecture.sh
	scripts/test-migrate-view-to-context.sh
	scripts/test-check-pins.sh
	scripts/test-check-specs.sh
	scripts/test-select-xcode.sh
	scripts/test-make-help.sh

# Fast unit tests only: every test target except the acceptance tests.
test-unit: ## unit tests only (no acceptance or performance tests)
	swift test --skip LuthorAcceptanceTests --skip LuthorPerformanceTests

# End-to-end behaviour tests only.
test-acceptance: ## end-to-end acceptance tests only
	swift test --filter LuthorAcceptanceTests

# Launch and action timings on synthetic logs of 1, 3 and 5 years; prints the numbers (BENCH lines).
bench: ## launch and action timings on synthetic 1, 3 and 5 year logs
	swift test --filter LuthorPerformanceTests

# What the Linux CI job runs, and what an agent session without Xcode can run: build and test the
# package alone (no app, no lint, no coverage gate).
test-linux: ## package build, tests and architecture check (the Linux CI job)
	swift build --force-resolved-versions
	swift test --force-resolved-versions
	scripts/check-architecture.sh

# A checkout from before pre-commit has git pointed at .githooks/, and pre-commit refuses to install then.
hooks: ## install the commit hooks of .pre-commit-config.yaml (once; needs pre-commit)
	@if [ "$$(git config core.hooksPath)" = .githooks ]; then git config --unset core.hooksPath; fi
	pre-commit install --install-hooks

# Applies infra/ to the GitHub repo settings: shows the plan and asks for "yes" before changing anything,
# so answering anything else is a dry run. CI applies it on the merge to main; see docs/developer-guide.md.
infra: infra-token ## Terraform: show GitHub repo setting changes, apply on yes (needs the variables in .env_template)
	$(TERRAFORM) -chdir=infra init -input=false
	$(TERRAFORM) -chdir=infra apply

infra-token: ## check the variables make infra needs are set
	@for v in GITHUB_TOKEN TF_CLOUD_ORGANIZATION TF_WORKSPACE; do \
	  if [ -z "$$(printenv $$v)" ]; then echo "$$v not set: see 'Repository settings' in docs/developer-guide.md"; exit 1; fi; \
	done
