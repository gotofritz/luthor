#!/usr/bin/env bash
# Tests for .github/scripts/release-swift/select-xcode.sh: it picks the newest stable Xcode of the pinned major version.
# Run: scripts/test-select-xcode.sh
set -uo pipefail

script="$(cd "$(dirname "$0")/../.github/scripts/release-swift" && pwd)/select-xcode.sh"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# expect <name> <wanted output or "FAIL"> <pinned major> <installed Xcodes...>
# An installed Xcode written link=target is a symlink, as the runner images have for each version.
expect() {
  local name="$1" wanted="$2" major="$3"
  shift 3
  rm -rf "$tmp/apps"
  mkdir -p "$tmp/apps"
  local app
  for app in "$@"; do
    if [[ "$app" == *=* ]]; then ln -s "$tmp/apps/${app#*=}" "$tmp/apps/${app%%=*}"; else mkdir "$tmp/apps/$app"; fi
  done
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
expect "release candidates are ignored" "Xcode_27.2.app" 27 Xcode_27.2.app Xcode_27.3_Release_Candidate.app
expect "a link to a release candidate is ignored" "Xcode_27.2.app" 27 Xcode_27.2.app \
  Xcode_27.3_Release_Candidate.app Xcode_27.3.app=Xcode_27.3_Release_Candidate.app
expect "a link to a stable Xcode is not" "Xcode_27.2.0.app" 27 Xcode_27.2.app Xcode_27.2.0.app=Xcode_27.2.app
expect "a major with no Xcode fails" FAIL 99 Xcode_26.1.app
expect "a major that is a prefix of another is not matched" FAIL 2 Xcode_26.1.app

((failures == 0)) && echo "select-xcode: all passed"
exit $((failures > 0))
