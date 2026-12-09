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
  mkdir -p "$1/.github/workflows" "$1/infra"
  cat >"$1/.github/workflows/ci.yml" <<YML
jobs:
  linux:
    container: swift:6.2@sha256:$sum
    steps:
      - uses: actions/checkout@$sha # v4.4.0
      - name: Local
        uses: ./.github/actions/thing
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
  cat >"$1/Makefile" <<MK
SWIFTLINT_VERSION := 0.63.2
SWIFTLINT_SHA256_LINUX := $sum
SWIFTLINT_SHA256_MACOS := $sum
MK
  cat >"$1/infra/repository.tf" <<TF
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
sed -i "s/@$sha # v4.4.0/@v4/" "$tmp/tag/.github/workflows/ci.yml"
expect bad "an action pinned to a tag" "$tmp/tag"

good "$tmp/short"
sed -i "s/@$sha/@0123456/" "$tmp/short/.github/workflows/ci.yml"
expect bad "an action pinned to a short hash" "$tmp/short"

good "$tmp/image"
sed -i "s/@sha256:$sum//" "$tmp/image/.github/workflows/ci.yml"
expect bad "a container image with no digest" "$tmp/image"

good "$tmp/dependabot"
rm "$tmp/dependabot/.github/dependabot.yml"
expect bad "no Dependabot file" "$tmp/dependabot"

good "$tmp/noswift"
sed -i '/"swift"/d' "$tmp/noswift/.github/dependabot.yml"
expect bad "Dependabot without the swift ecosystem" "$tmp/noswift"

good "$tmp/noactions"
sed -i '/github-actions/d' "$tmp/noactions/.github/dependabot.yml"
expect bad "Dependabot without github-actions" "$tmp/noactions"

good "$tmp/checksum"
sed -i '/SWIFTLINT_SHA256_LINUX/d' "$tmp/checksum/Makefile"
expect bad "no SwiftLint checksum for Linux" "$tmp/checksum"

good "$tmp/badsum"
sed -i 's/SWIFTLINT_SHA256_MACOS := .*/SWIFTLINT_SHA256_MACOS := abc/' "$tmp/badsum/Makefile"
expect bad "a SwiftLint checksum that is not a sha256" "$tmp/badsum"

good "$tmp/scanning"
sed -i '/secret_scanning_push_protection/,+2d' "$tmp/scanning/infra/repository.tf"
expect bad "no push protection in Terraform" "$tmp/scanning"

good "$tmp/xcode"
rm "$tmp/xcode/.xcode-version"
expect bad "no pinned Xcode" "$tmp/xcode"

((failures == 0)) && echo "check-pins: all passed"
exit $((failures > 0))
