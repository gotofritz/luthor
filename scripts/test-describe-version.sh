#!/usr/bin/env bash
# Tests for mk/swift/describe-version.sh, in a throwaway repository. Run: scripts/test-describe-version.sh
set -uo pipefail

script="$(cd "$(dirname "$0")/../mk/swift" && pwd)/describe-version.sh"
failures=0
repo="$(mktemp -d)"
trap 'rm -rf "$repo"' EXIT
cd "$repo" || exit 2
git init -q
git config user.email t@example.com
git config user.name t
git config commit.gpgsign false

# expect <pattern the version must match> <what it is about>
expect() {
  local got
  got="$("$script")"
  if [[ ! "$got" =~ $1 ]]; then
    echo "FAIL: $2: expected /$1/, got '$got'"
    failures=$((failures + 1))
  fi
}

git commit -q --allow-empty -m "feat: first"
expect '^[0-9a-f]{7,}$' "no tag: the commit"

git tag v0.35.1
git tag v1.0.1
expect '^v1\.0\.1$' "two tags on one commit: the highest, which git describe alone would not pick"

git commit -q --allow-empty -m "refactor: later"
expect '^v1\.0\.1-1-g[0-9a-f]+$' "a commit after them counts from the highest"

echo x >untracked && git add untracked
expect '^v1\.0\.1-1-g[0-9a-f]+-dirty$' "a changed tree is marked"

((failures == 0)) && echo "describe-version: all passed"
exit $((failures > 0))
