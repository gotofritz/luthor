#!/usr/bin/env bash
# Checks `make help`: it succeeds, is the default goal, and lists every .PHONY target of the
# Makefile and of the shared makefiles in mk/.
# Run: scripts/test-make-help.sh
set -uo pipefail

cd "$(dirname "$0")/.."
failures=0

help="$(make --no-print-directory help 2>&1)" || { echo "FAIL: make help failed"; failures=$((failures + 1)); }
plain="$(sed $'s/\033\\[[0-9;]*m//g' <<<"$help")" # without the colours

default="$(make --no-print-directory -n 2>&1 | head -1)"
if [[ "$default" != *help* && "$(make --no-print-directory 2>&1)" != "$help" ]]; then
  echo "FAIL: plain make is not make help"
  failures=$((failures + 1))
fi

targets="$(sed -n 's/^\.PHONY: *//p' Makefile mk/*.mk)"
for target in $targets; do
  if ! grep -Eq "^ *$target( |$)" <<<"$plain"; then
    echo "FAIL: make help does not list '$target'"
    failures=$((failures + 1))
  fi
done

# The names every repository shares.
for target in help qa lint lint-fix fmt test test-cov setup install; do
  if ! grep -Eq "^ *$target( |$)" <<<"$plain"; then
    echo "FAIL: there is no '$target' target"
    failures=$((failures + 1))
  fi
done

if [[ $failures -gt 0 ]]; then
  echo "make-help: $failures failure(s)"
  exit 1
fi
echo "make-help: all checks passed"
