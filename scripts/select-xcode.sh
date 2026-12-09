#!/usr/bin/env bash
# Prints the path of the newest stable Xcode of the major version in .xcode-version, so CI builds with
# the toolchain the repo names and not with whatever the runner image has newest. Fails if there is none.
#
#   sudo xcode-select -s "$(scripts/select-xcode.sh)"
#
# XCODE_APPS_DIR and XCODE_PIN_FILE point it at other places, for the tests.
set -euo pipefail

apps="${XCODE_APPS_DIR:-/Applications}"
pin_file="${XCODE_PIN_FILE:-$(dirname "$0")/../.xcode-version}"
major="$(tr -d '[:space:]' <"$pin_file")"

if [[ ! "$major" =~ ^[0-9]+$ ]]; then
  echo "$pin_file: want a major version number, got '$major'" >&2
  exit 1
fi

# Xcode_26.2.app matches; Xcode_26.2_beta.app and Xcode_26.2_Beta_2.app do not.
found="$(ls -d "$apps"/Xcode_"$major".*.app "$apps"/Xcode_"$major".app 2>/dev/null | grep -iv beta | sort -V | tail -1 || true)"
if [[ -z "$found" ]]; then
  echo "no stable Xcode $major in $apps" >&2
  exit 1
fi
echo "$found"
