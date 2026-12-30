#!/usr/bin/env bash
# Tests for mk/swift/latest-version-tag.sh, in a throwaway repository. Run: scripts/test-latest-version-tag.sh
set -uo pipefail

script="$(cd "$(dirname "$0")/../mk/swift" && pwd)/latest-version-tag.sh"
failures=0
repo="$(mktemp -d)"
trap 'rm -rf "$repo"' EXIT
cd "$repo" || exit 2
git init -q
git config user.email t@example.com
git config user.name t
git config commit.gpgsign false

# expect <tag the script should print, "" for none> <what it is about>
expect() {
  local got
  got="$("$script")"
  if [[ "$got" != "$1" ]]; then
    echo "FAIL: $2: expected '$1', got '$got'"
    failures=$((failures + 1))
  fi
}

git commit -q --allow-empty -m "feat: first"
expect "" "no tag"

git tag v0.9.0
git commit -q --allow-empty -m "feat: second"
git tag v0.10.0
expect "v0.10.0" "versions compare as numbers, not text"

git commit -q --allow-empty -m "refactor!: breaking"
git tag v0.11.0
git tag v1.0.0
expect "v1.0.0" "two tags on one commit: the highest wins, as git describe would pick either"

git commit -q --allow-empty -m "fix: later"
git tag v0.11.1
expect "v1.0.0" "a lower version tagged later does not win"

git tag not-a-version
git tag v2.0.0-rc1
expect "v1.0.0" "names that are not vX.Y.Z are ignored"

git checkout -q -b side v0.9.0
git commit -q --allow-empty -m "feat: elsewhere"
git tag v3.0.0
git checkout -q -
expect "v1.0.0" "a tag on a commit that is not in the history is ignored"

((failures == 0)) && echo "latest-version-tag: all passed"
exit $((failures > 0))
