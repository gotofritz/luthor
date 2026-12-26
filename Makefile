# Single entry point for local development and CI. `make qa` is exactly what CI runs.
# `help` and `test-hooks` come from mk/common.mk, which other repositories share: frip manages it, don't edit it here.

SWIFTLINT_VERSION := 0.63.2
# SHA-256 of the SwiftLint downloads of that version (`make tools` refuses a file that does not match):
# the static Linux zip and the macOS portable zip. Update both with SWIFTLINT_VERSION.
SWIFTLINT_SHA256_LINUX := dd1017cfd20a1457f264590bcb5875a6ee06cd75b9a9d4f77cd43a552499143b
SWIFTLINT_SHA256_MACOS := c59a405c85f95b92ced677a500804e081596a4cae4a6a485af76065557d6ed29
# swift-format ships with the Swift toolchain, so its version follows the toolchain.
SWIFT_FORMAT ?= swift format
SWIFTLINT ?= $(if $(wildcard .tools/swiftlint),.tools/swiftlint,swiftlint)
SWIFT_PATHS := Package.swift Sources Tests App
# The Mac app's Xcode build output; under .build so it is ignored like SwiftPM's.
APP_DERIVED_DATA := .build/xcode
# Lowest line coverage of Sources/ that `make test-cov` (and so CI) accepts, in percent.
COVERAGE_MIN := 90
COVERAGE_REPORT := .build/coverage.txt
APP_BUILD := $(APP_DERIVED_DATA)/Build/Products/Release/Luthor.app
# Where `make install` puts the app.
APP_INSTALL_DIR ?= /Applications
# Release zips; named after the tag on a tagged commit.
DIST := .build/dist
VERSION ?= $(shell scripts/describe-version.sh)
# What About Luthor shows: the version's x.y.z (empty if untagged) and the commit count as the build.
APP_VERSION := $(shell scripts/app-version.sh '$(VERSION)')
APP_BUILD_NUMBER := $(shell git rev-list --count HEAD 2>/dev/null)
TERRAFORM ?= terraform

# Extra swift test arguments, e.g. make test ARGS="--filter EmptyInboxTests"
ARGS ?=

include mk/common.mk

.PHONY: setup fmt lint-fix swiftlint swiftlint-version lint architecture pins specs lint-files build test test-scripts test-cov test-unit test-acceptance bench test-linux app install dist qa hooks tools infra infra-token

setup: tools hooks ## prepare a clone: the pinned SwiftLint and the git hooks

fmt: ## apply swift-format
	$(SWIFT_FORMAT) --in-place --recursive $(SWIFT_PATHS)

lint-fix: swiftlint-version ## apply SwiftLint's automatic fixes, then swift-format
	$(SWIFTLINT) lint --fix --quiet
	$(SWIFT_FORMAT) --in-place --recursive $(SWIFT_PATHS)

swiftlint: swiftlint-version ## run SwiftLint (strict)
	$(SWIFTLINT) lint --strict --quiet

swiftlint-version: ## check the installed SwiftLint is the pinned one
	@found="$$($(SWIFTLINT) version 2>/dev/null)"; \
	if [ -z "$$found" ]; then \
	  echo "SwiftLint not installed: run 'make tools'"; exit 1; \
	elif [ "$$found" != "$(SWIFTLINT_VERSION)" ]; then \
	  echo "SwiftLint $$found found, $(SWIFTLINT_VERSION) pinned: run 'make tools'"; exit 1; \
	fi

lint: swiftlint architecture pins specs ## format check, SwiftLint, the architecture rules, the pins and the specs
	$(SWIFT_FORMAT) lint --strict --recursive $(SWIFT_PATHS)

# Architecture rules (domain purity, layer boundaries) and the AGENTS.md code map, checked by script.
architecture: ## domain purity, layer boundaries and the AGENTS.md code map
	scripts/check-architecture.sh

# Everything a build downloads or runs is pinned (Actions by SHA, container digest, SwiftLint checksum, Xcode).
pins: ## check the build's dependencies are pinned (Actions, container, SwiftLint, Xcode, Dependabot)
	scripts/check-pins.sh

# Every scenario in openspec/specs has a test that names it, and every such name is a scenario. Needs node and the
# `openspec` command (npm install -g @fission-ai/openspec); CI installs the version it pins.
specs: ## every OpenSpec scenario has a test, and every test's scenario exists (needs openspec)
	node scripts/check-specs.mjs

# Format check and lint on the given files only; used by the pre-commit hook.
lint-files: swiftlint-version ## format check and lint on FILES only (pre-commit hook)
	$(SWIFT_FORMAT) lint --strict $(FILES)
	$(SWIFTLINT) lint --strict --quiet $(FILES)

build: ## swift build
	swift build --force-resolved-versions

test: ## swift test, without coverage (narrow with ARGS="--filter <name>")
	swift test $(ARGS)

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
	scripts/test-retry-without-runner.sh
	scripts/test-make-help.sh

# Runs the tests with coverage on and fails below COVERAGE_MIN percent line coverage of Sources/.
test-cov: ## swift test with coverage; fails under COVERAGE_MIN percent
	swift test --enable-code-coverage
	scripts/coverage-report.sh >$(COVERAGE_REPORT)
	@cat $(COVERAGE_REPORT)
	scripts/check-coverage.sh $(COVERAGE_MIN) $(COVERAGE_REPORT)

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

# Builds the Mac app, ad-hoc signed, into $(APP_BUILD), with the version of the tag it is built from.
app: ## build the Mac app into .build/xcode
	xcodebuild -project App/Luthor.xcodeproj -scheme Luthor -configuration Release \
	  -destination 'generic/platform=macOS' -derivedDataPath $(APP_DERIVED_DATA) -quiet \
	  $(if $(APP_VERSION),MARKETING_VERSION=$(APP_VERSION)) \
	  $(if $(APP_BUILD_NUMBER),CURRENT_PROJECT_VERSION=$(APP_BUILD_NUMBER)) build

# Builds the app and installs it into $(APP_INSTALL_DIR).
install: app ## build the app and install it into APP_INSTALL_DIR (/Applications)
	mkdir -p $(APP_INSTALL_DIR)
	rm -rf $(APP_INSTALL_DIR)/Luthor.app
	ditto $(APP_BUILD) $(APP_INSTALL_DIR)/Luthor.app

# Zips the app into $(DIST), as attached to a GitHub Release.
dist: app ## zip the app into .build/dist, as a release does
	rm -rf $(DIST)
	mkdir -p $(DIST)
	ditto -c -k --keepParent $(APP_BUILD) '$(DIST)/Luthor-$(VERSION).zip'

qa: lint build test-scripts test-hooks test-cov app ## everything that must pass before a PR, exactly what CI runs; changes no file

hooks: ## point git at .githooks/ (once)
	git config core.hooksPath .githooks

# Installs the pinned SwiftLint into .tools/: the macOS portable build, or the static Linux one.
# The Linux build has no SourceKit, so it skips the few rules that need it.
tools: ## install the pinned SwiftLint into .tools/ (once)
	mkdir -p .tools
	if [ "$$(uname -s)" = Linux ]; then \
	  asset=swiftlint_linux_amd64.zip; sum=$(SWIFTLINT_SHA256_LINUX); inner=swiftlint-static; \
	else \
	  asset=portable_swiftlint.zip; sum=$(SWIFTLINT_SHA256_MACOS); inner=swiftlint; \
	fi; \
	curl -fsSL -o .tools/swiftlint.zip \
	  https://github.com/realm/SwiftLint/releases/download/$(SWIFTLINT_VERSION)/$$asset; \
	echo "$$sum  .tools/swiftlint.zip" | shasum -a 256 -c - \
	  || { echo "SwiftLint download does not match its pinned checksum"; exit 1; }; \
	unzip -o -q .tools/swiftlint.zip $$inner -d .tools; \
	if [ "$$inner" != swiftlint ]; then mv .tools/$$inner .tools/swiftlint; fi
	rm .tools/swiftlint.zip
	.tools/swiftlint version

# Applies infra/ to the GitHub repo settings: shows the plan and asks for "yes" before changing anything,
# so answering anything else is a dry run. CI applies it on the merge to main; see README.
infra: infra-token ## Terraform: show GitHub repo setting changes, apply on yes (needs the variables in .env_template)
	$(TERRAFORM) -chdir=infra init -input=false
	$(TERRAFORM) -chdir=infra apply

infra-token: ## check the variables make infra needs are set
	@for v in GITHUB_TOKEN TF_CLOUD_ORGANIZATION TF_WORKSPACE; do \
	  if [ -z "$$(printenv $$v)" ]; then echo "$$v not set: see 'Repository settings' in README.md"; exit 1; fi; \
	done
