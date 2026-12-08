#!/usr/bin/env bash
# One-off migration for the rename of "view" to "context" (2026-12-08): rewrites the
# event log files so they use the new names. Delete this script, its test and the
# fixture Tests/LuthorStoreTests/Fixtures/pre-context-golden-log.jsonl once every Mac
# has been migrated.
#
# What changes in each line (nothing else is touched):
#   "viewID":            -> "contextID":
#   "type":"ViewCreated" -> "type":"ContextCreated"
#   "type":"ViewRenamed" -> "type":"ContextRenamed"
#   "type":"TaskMovedToView" -> "type":"TaskMovedToContext"
#
# Usage: scripts/migrate-view-to-context.sh [--check] FILE_OR_FOLDER...
#   A folder stands for every events*.jsonl in it (the log folder holds one file per Mac,
#   events-<device>.jsonl; the Home Folder log is ~/.luthor/events.jsonl).
#   --check lists the files that still need migrating and changes nothing (exit 1 if any).
#
# Quit Luthor on every Mac first, then migrate every device's file, then start the new
# build. For each file the script makes a private backup, FILE.pre-context, which must be
# byte for byte the original before anything is rewritten; it refuses to overwrite an
# earlier backup, and only swaps the new file in when it has as many lines as the old one
# and no old name is left. Running it again on a migrated file does nothing.
set -euo pipefail

legacy='"viewID":|"type":"(ViewCreated|ViewRenamed|TaskMovedToView)"'

fail() {
  echo "migrate-view-to-context: $*" >&2
  exit 2
}

migrate_file() {
  local file="$1" check="$2"
  [[ -f "$file" ]] || fail "$file is not a file"
  if ! grep -Eq "$legacy" "$file"; then
    echo "up to date: $file"
    return 0
  fi
  if [[ "$check" == yes ]]; then
    echo "needs migrating: $file"
    return 1
  fi
  local backup="$file.pre-context"
  [[ ! -e "$backup" ]] || fail "$backup exists already; move it away first"
  (umask 077 && cp "$file" "$backup")
  cmp -s "$file" "$backup" || fail "the backup of $file differs from it; nothing was changed"

  local temporary
  temporary="$(umask 077 && mktemp "$file.migrating.XXXXXX")"
  sed -E \
    -e 's/"viewID":/"contextID":/g' \
    -e 's/"type":"ViewCreated"/"type":"ContextCreated"/g' \
    -e 's/"type":"ViewRenamed"/"type":"ContextRenamed"/g' \
    -e 's/"type":"TaskMovedToView"/"type":"TaskMovedToContext"/g' \
    "$file" >"$temporary"
  if [[ "$(grep -c "" "$file")" != "$(grep -c "" "$temporary")" ]] || grep -Eq "$legacy" "$temporary"; then
    rm -f "$temporary"
    fail "the migrated copy of $file is not right; nothing was changed (backup: $backup)"
  fi
  chmod 600 "$temporary"
  mv "$temporary" "$file"
  echo "migrated: $file (backup: $backup)"
}

check=no
if [[ "${1:-}" == --check ]]; then
  check=yes
  shift
fi
[[ $# -gt 0 ]] || fail "usage: $0 [--check] FILE_OR_FOLDER..."

pending=0
for argument in "$@"; do
  if [[ -d "$argument" ]]; then
    found=0
    for file in "$argument"/events*.jsonl; do
      [[ -e "$file" ]] || continue
      found=1
      migrate_file "$file" "$check" || pending=1
    done
    [[ "$found" == 1 ]] || fail "no events*.jsonl in $argument"
  else
    migrate_file "$argument" "$check" || pending=1
  fi
done
exit "$pending"
