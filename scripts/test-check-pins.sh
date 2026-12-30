#!/usr/bin/env bash
# Tests for check-pins.sh: a tree that is pinned everywhere passes, and each unpinned thing fails it.
# Run: scripts/test-check-pins.sh
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/check-pins.sh"
failures=0
sha=0123456789abcdef0123456789abcdef01234567
sum=0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef

# good <dir>: a minimal tree that passes.
good() {
  mkdir -p "$1/.github/workflows" "$1/infra/modules/repository" "$1/mk"
  cat >"$1/.github/workflows/ci.yml" <<YML
jobs:
  linux:
    container: swift:6.2@sha256:$sum
    steps:
      - uses: actions/checkout@$sha # v4.4.0
      - name: Local
        uses: ./.github/actions/thing
      - name: Install OpenSpec
        run: npm install -g @fission-ai/openspec@2.4.1
YML
  cat >"$1/.github/dependabot.yml" <<YML
version: 2
updates:
  - package-ecosystem: "swift"
    directory: "/"
    schedule:
      interval: "weekly"
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
YML
  cat >"$1/mk/swift.mk" <<MK
SWIFTLINT_VERSION := 0.63.2
SWIFTLINT_SHA256_LINUX := $sum
SWIFTLINT_SHA256_MACOS := $sum
MK
  cat >"$1/infra/modules/repository/main.tf" <<TF
resource "github_repository" "luthor" {
  security_and_analysis {
    secret_scanning {
      status = "enabled"
    }
    secret_scanning_push_protection {
      status = "enabled"
    }
  }
}
TF
  echo 26 >"$1/.xcode-version"
}

# edit <file> <sed script>: sed -i differs between GNU and macOS, so write a copy and move it back.
edit() {
  sed "$2" "$1" >"$1.new" && mv "$1.new" "$1"
}

# expect <ok|bad> <name> <dir>
expect() {
  local status=ok
  "$script" "$3" >/dev/null 2>&1 || status=bad
  if [[ "$status" != "$1" ]]; then
    echo "FAIL: expected $1 for $2"
    failures=$((failures + 1))
  fi
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

good "$tmp/good"
expect ok "a pinned tree" "$tmp/good"

good "$tmp/tag"
edit "$tmp/tag/.github/workflows/ci.yml" "s/@$sha # v4.4.0/@v4/"
expect bad "an action pinned to a tag" "$tmp/tag"

good "$tmp/short"
edit "$tmp/short/.github/workflows/ci.yml" "s/@$sha/@0123456/"
expect bad "an action pinned to a short hash" "$tmp/short"

good "$tmp/image"
edit "$tmp/image/.github/workflows/ci.yml" "s/@sha256:$sum//"
expect bad "a container image with no digest" "$tmp/image"

good "$tmp/dependabot"
rm "$tmp/dependabot/.github/dependabot.yml"
expect bad "no Dependabot file" "$tmp/dependabot"

good "$tmp/noswift"
edit "$tmp/noswift/.github/dependabot.yml" '/"swift"/d'
expect bad "Dependabot without the swift ecosystem" "$tmp/noswift"

good "$tmp/noactions"
edit "$tmp/noactions/.github/dependabot.yml" '/github-actions/d'
expect bad "Dependabot without github-actions" "$tmp/noactions"

good "$tmp/checksum"
edit "$tmp/checksum/mk/swift.mk" '/SWIFTLINT_SHA256_LINUX/d'
expect bad "no SwiftLint checksum for Linux" "$tmp/checksum"

good "$tmp/badsum"
edit "$tmp/badsum/mk/swift.mk" 's/SWIFTLINT_SHA256_MACOS := .*/SWIFTLINT_SHA256_MACOS := abc/'
expect bad "a SwiftLint checksum that is not a sha256" "$tmp/badsum"

good "$tmp/scanning"
edit "$tmp/scanning/infra/modules/repository/main.tf" '/secret_scanning_push_protection/,/^    }/d'
expect bad "no push protection in Terraform" "$tmp/scanning"

good "$tmp/xcode"
rm "$tmp/xcode/.xcode-version"
expect bad "no pinned Xcode" "$tmp/xcode"

good "$tmp/openspec"
edit "$tmp/openspec/.github/workflows/ci.yml" 's/openspec@2.4.1/openspec/'
expect bad "OpenSpec installed with no version" "$tmp/openspec"

good "$tmp/openspec-tag"
edit "$tmp/openspec-tag/.github/workflows/ci.yml" 's/openspec@2.4.1/openspec@latest/'
expect bad "OpenSpec installed at a moving tag" "$tmp/openspec-tag"

((failures == 0)) && echo "check-pins: all passed"
exit $((failures > 0))
