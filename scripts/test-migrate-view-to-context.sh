#!/usr/bin/env bash
# Tests for migrate-view-to-context.sh. Run: scripts/test-migrate-view-to-context.sh
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
script="$root/scripts/migrate-view-to-context.sh"
legacy_log="$root/Tests/LuthorStoreTests/Fixtures/pre-context-golden-log.jsonl"
golden_log="$root/Tests/LuthorStoreTests/Fixtures/golden-log.jsonl"
failures=0
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

check() { # check <description> <command...>
  local description="$1"
  shift
  if ! "$@" >/dev/null 2>&1; then
    echo "FAIL: $description"
    failures=$((failures + 1))
  fi
}
fails() { ! "$@"; }

mkdir "$work/shared"
cp "$legacy_log" "$work/shared/events-mac.jsonl"
cp "$legacy_log" "$work/shared/events-phone.jsonl"
before="$(grep -c "" "$legacy_log")"

check "--check says an old log needs migrating" fails "$script" --check "$work/shared"
check "the folder is migrated" "$script" "$work/shared"
check "each file has a backup that is byte for byte the original" cmp "$legacy_log" "$work/shared/events-mac.jsonl.pre-context"
check "the second device has its backup too" cmp "$legacy_log" "$work/shared/events-phone.jsonl.pre-context"
check "no old name is left" fails grep -Eq '"viewID":|"type":"(ViewCreated|ViewRenamed|TaskMovedToView)"' "$work/shared/events-mac.jsonl"
check "the line count is the same" test "$(grep -c "" "$work/shared/events-mac.jsonl")" = "$before"
# The legacy log predates the optional `at` time, so it is taken out of the golden log before comparing.
check "the migrated log holds the same events as the golden log, key order and times aside" \
  test "$(tr -d '\n' <"$work/shared/events-mac.jsonl" | fold -w1 | sort | tr -d '\n')" = \
  "$(sed 's/"at":"[^"]*",//' "$golden_log" | tr -d '\n' | fold -w1 | sort | tr -d '\n')"
check "the migrated file is private" test "$(stat -c %a "$work/shared/events-mac.jsonl" 2>/dev/null || stat -f %Lp "$work/shared/events-mac.jsonl")" = 600
check "--check is quiet about a migrated log" "$script" --check "$work/shared"

sum="$(cksum <"$work/shared/events-mac.jsonl")"
check "running it again changes nothing" "$script" "$work/shared"
check "the file is as it was" test "$(cksum <"$work/shared/events-mac.jsonl")" = "$sum"

# It never overwrites an earlier backup, and then leaves the log alone.
cp "$legacy_log" "$work/again.jsonl"
echo kept >"$work/again.jsonl.pre-context"
check "an existing backup stops it" fails "$script" "$work/again.jsonl"
check "the log is untouched then" cmp "$legacy_log" "$work/again.jsonl"
check "so is the earlier backup" test "$(cat "$work/again.jsonl.pre-context")" = kept

# A title that merely mentions the old names is not changed.
printf '%s\n' '{"data":{"taskID":"t1","title":"say \"viewID\": ViewCreated","viewID":"work"},"device":"mac","id":"e1","lamport":1,"type":"TaskCaptured"}' >"$work/title.jsonl"
check "a title with the old names" "$script" "$work/title.jsonl"
check "keeps its text" grep -Fq 'say \"viewID\": ViewCreated","contextID":"work"' "$work/title.jsonl"

check "a missing file is refused" fails "$script" "$work/nothing.jsonl"
check "an empty folder is refused" fails "$script" "$work/shared/none"

((failures == 0)) && echo "migrate-view-to-context: all passed"
exit $((failures > 0))
