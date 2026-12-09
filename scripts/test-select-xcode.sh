#!/usr/bin/env bash
# Tests for select-xcode.sh: it picks the newest stable Xcode of the pinned major version.
# Run: scripts/test-select-xcode.sh
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/select-xcode.sh"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# expect <name> <wanted output or "FAIL"> <pinned major> <installed Xcodes...>
expect() {
  local name="$1" wanted="$2" major="$3"
  shift 3
  rm -rf "$tmp/apps"
  mkdir -p "$tmp/apps"
  local app
  for app in "$@"; do mkdir "$tmp/apps/$app"; done
  echo "$major" >"$tmp/pin"
  local got
  if got="$(XCODE_APPS_DIR="$tmp/apps" XCODE_PIN_FILE="$tmp/pin" "$script" 2>/dev/null)"; then
    got="${got#"$tmp/apps/"}"
  else
    got=FAIL
  fi
  if [[ "$got" != "$wanted" ]]; then
    echo "FAIL: $name: wanted '$wanted', got '$got'"
    failures=$((failures + 1))
  fi
}

expect "the newest of the pinned major" "Xcode_26.10.app" 26 Xcode_26.2.app Xcode_26.10.app Xcode_26.9.app
expect "other majors are ignored" "Xcode_26.1.app" 26 Xcode_26.1.app Xcode_27.0.app Xcode_16.4.app
expect "betas are ignored" "Xcode_26.1.app" 26 Xcode_26.1.app Xcode_26.2_beta.app Xcode_26.2_Beta_2.app
expect "a major with no Xcode fails" FAIL 99 Xcode_26.1.app
expect "a major that is a prefix of another is not matched" FAIL 2 Xcode_26.1.app

((failures == 0)) && echo "select-xcode: all passed"
exit $((failures > 0))
