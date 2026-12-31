#!/usr/bin/env bash
# code-changed.sh <base commit> [language]: prints code=false when the commits since <base> touch only files
# that no check reads, else code=true. The shared CI calls it for a pull request, and skips its checks on false.
#
# The list is what is safe to skip: a path that is not on it runs everything. docs/code-map.md is the exception
# among the docs, since `make architecture` checks it. pr-title.yml is only read by the title check, .githooks/
# only runs locally, and .env_template holds the placeholder of a token for `make infra`.
set -euo pipefail

safe='^(docs/|\.claude/|infra/|LICENSE|README\.md$|(AGENTS|CLAUDE)\.md$|\.github/workflows/pr-title\.yml$|\.githooks/|\.env_template$)'

files="$(git diff --name-only --no-renames "$1" HEAD)"
if grep -qxF docs/code-map.md <<<"$files" || grep -qvE "$safe" <<<"$files"; then
  echo "code=true"
else
  echo "code=false"
fi
