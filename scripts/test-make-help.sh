#!/usr/bin/env bash
# Checks `make help`: it succeeds, is the default goal, and lists every .PHONY target of the Makefile.
# Run: scripts/test-make-help.sh
set -uo pipefail

cd "$(dirname "$0")/.."
failures=0

help="$(make --no-print-directory help 2>&1)" || { echo "FAIL: make help failed"; failures=$((failures + 1)); }

default="$(make --no-print-directory -n 2>&1 | head -1)"
if [[ "$default" != *help* && "$(make --no-print-directory 2>&1)" != "$help" ]]; then
  echo "FAIL: plain make is not make help"
  failures=$((failures + 1))
fi

targets="$(sed -n 's/^\.PHONY: *//p' Makefile)"
for target in $targets; do
  if ! grep -Eq "^ *$target( |$)" <<<"$help"; then
    echo "FAIL: make help does not list '$target'"
    failures=$((failures + 1))
  fi
done

if [[ $failures -gt 0 ]]; then
  echo "make-help: $failures failure(s)"
  exit 1
fi
echo "make-help: all checks passed"
