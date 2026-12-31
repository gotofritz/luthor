# Shared by every Swift repository. Managed by frip: change it only when every
# repository should get the change, then run `frip adopt make swift --pr`. A
# repository's own targets go in its Makefile.
#
# For a Swift package at the top of the repository and, when there is one, the
# Mac app built on it. A repository with an app adds it to the checks with
# `qa: app`.
#
# Settings, given in the Makefile above the include line:
#   SWIFT_PATHS      what the format check and the fixers look at, Package.swift,
#                    Sources and Tests unless set
#   COVERAGE_MIN     the lowest line coverage of Sources/ test-cov accepts, in percent
#   APP              the Mac app's name (needed by app, install and dist)
#   APP_PROJECT      its Xcode project, App/$(APP).xcodeproj unless set
#   APP_INSTALL_DIR  where make install puts it, /Applications unless set

.PHONY: setup tools fmt lint lint-fix lint-files swiftlint swiftlint-version build test test-cov app install dist qa

SWIFT_PATHS ?= Package.swift Sources Tests
COVERAGE_MIN ?= 85
COVERAGE_REPORT := .build/coverage.txt

# Update the checksums with the version: `make tools` refuses a file that does
# not match. They are of the static Linux zip and the macOS portable zip.
SWIFTLINT_VERSION := 0.63.2
SWIFTLINT_SHA256_LINUX := dd1017cfd20a1457f264590bcb5875a6ee06cd75b9a9d4f77cd43a552499143b
SWIFTLINT_SHA256_MACOS := c59a405c85f95b92ced677a500804e081596a4cae4a6a485af76065557d6ed29
SWIFTLINT ?= $(if $(wildcard .tools/swiftlint),.tools/swiftlint,swiftlint)
# swift-format ships with the Swift toolchain, so its version follows the toolchain.
SWIFT_FORMAT ?= swift format

APP ?= $(error APP is not set: give the Mac app's name in the Makefile, above "include mk/swift.mk")
APP_PROJECT ?= App/$(APP).xcodeproj
APP_INSTALL_DIR ?= /Applications
# Under .build, so that it is ignored like SwiftPM's own output.
APP_DERIVED_DATA := .build/xcode
APP_BUILD = $(APP_DERIVED_DATA)/Build/Products/Release/$(APP).app
# Release zips; named after the tag on a tagged commit.
DIST := .build/dist

# From the highest vX.Y.Z tag. The app shows its x.y.z, and the commit count as
# the build; without a tag, the project's own version stays.
VERSION ?= $(shell bash mk/swift/describe-version.sh)
APP_VERSION = $(shell bash mk/swift/app-version.sh '$(VERSION)')
APP_BUILD_NUMBER = $(shell git rev-list --count HEAD 2>/dev/null)

# No recipe here, so a repository can add its own steps: `setup: hooks`.
setup: tools ## Prepare a clone: the pinned SwiftLint

# The Linux build has no SourceKit, so it skips the few rules that need it.
tools: ## Install the pinned SwiftLint into .tools/ (once)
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

fmt: ## Format the code
	$(SWIFT_FORMAT) --in-place --recursive $(SWIFT_PATHS)

# A repository can add its own checks: `lint: architecture`.
lint: swiftlint ## Check the code and its formatting; changes no file
	$(SWIFT_FORMAT) lint --strict --recursive $(SWIFT_PATHS)

lint-fix: swiftlint-version ## Apply SwiftLint's automatic fixes, then format
	$(SWIFTLINT) lint --fix --quiet
	$(SWIFT_FORMAT) --in-place --recursive $(SWIFT_PATHS)

lint-files: swiftlint-version ## Check FILES only, for a commit hook
	$(SWIFT_FORMAT) lint --strict $(FILES)
	$(SWIFTLINT) lint --strict --quiet $(FILES)

swiftlint: swiftlint-version ## Run SwiftLint alone (strict)
	$(SWIFTLINT) lint --strict --quiet

swiftlint-version: ## Check that the installed SwiftLint is the pinned one
	@found="$$($(SWIFTLINT) version 2>/dev/null)"; \
	if [ -z "$$found" ]; then \
	  echo "SwiftLint not installed: run 'make tools'"; exit 1; \
	elif [ "$$found" != "$(SWIFTLINT_VERSION)" ]; then \
	  echo "SwiftLint $$found found, $(SWIFTLINT_VERSION) pinned: run 'make tools'"; exit 1; \
	fi

build: ## Build the package, with the versions in Package.resolved
	swift build --force-resolved-versions

# Extra swift test arguments, e.g. make test ARGS="--filter EmptyInboxTests"
ARGS ?=

test: ## Run the tests, without coverage (narrow with ARGS="--filter <name>")
	swift test $(ARGS)

test-cov: ## Run all tests and fail under COVERAGE_MIN
	swift test --enable-code-coverage
	bash mk/swift/coverage-report.sh >$(COVERAGE_REPORT)
	@cat $(COVERAGE_REPORT)
	bash mk/swift/check-coverage.sh $(COVERAGE_MIN) $(COVERAGE_REPORT)

app: ## Build the Mac app into .build/xcode, signed ad hoc (needs Xcode)
	xcodebuild -project $(APP_PROJECT) -scheme $(APP) -configuration Release \
	  -destination 'generic/platform=macOS' -derivedDataPath $(APP_DERIVED_DATA) -quiet \
	  $(if $(APP_VERSION),MARKETING_VERSION=$(APP_VERSION)) \
	  $(if $(APP_BUILD_NUMBER),CURRENT_PROJECT_VERSION=$(APP_BUILD_NUMBER)) build

install: app ## Build the Mac app and install it into APP_INSTALL_DIR (/Applications)
	mkdir -p $(APP_INSTALL_DIR)
	rm -rf $(APP_INSTALL_DIR)/$(APP).app
	ditto $(APP_BUILD) $(APP_INSTALL_DIR)/$(APP).app

dist: app ## Zip the Mac app into .build/dist, as a release does
	rm -rf $(DIST)
	mkdir -p $(DIST)
	ditto -c -k --keepParent $(APP_BUILD) '$(DIST)/$(APP)-$(VERSION).zip'

# No recipe here, so a repository can add its own checks: `qa: app`.
qa: lint build test-cov ## Everything that must pass before a PR; changes no file
