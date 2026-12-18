#!/usr/bin/env bash
# Tests for check-specs.mjs on small fixture repos. Needs node and the `openspec` command.
# Run: scripts/test-check-specs.sh
set -uo pipefail

script="$(cd "$(dirname "$0")" && pwd)/check-specs.mjs"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failures=0

if ! command -v openspec >/dev/null 2>&1; then
  echo "FAIL: openspec not found: npm install -g @fission-ai/openspec"
  exit 1
fi

# fixture <name>: a repo with one spec of two scenarios, both covered by a test, in $tmp/<name>.
fixture() {
  local dir="$tmp/$1"
  mkdir -p "$dir/openspec/specs/web-ui" "$dir/Tests/LuthorDomainTests" "$dir/Tests/LuthorStoreTests"
  cat >"$dir/openspec/specs/web-ui/spec.md" <<'SPEC'
# web-ui

## Purpose
Serves pages.

## Requirements

### Requirement: Serve
The app SHALL serve pages.

#### Scenario: Serve
- **WHEN** it starts
- **THEN** it serves

#### Scenario: Port taken
- **WHEN** the port is taken
- **THEN** it says so
SPEC
  cat >"$dir/Tests/LuthorDomainTests/ServeTests.swift" <<'SWIFT'
import Testing

@Suite("When it starts")
struct ServeTests {
  @Test("it serves", .scenario("web-ui", "Serve"))
  func serves() {}

  @Test(
    "it says the port is taken",
    .scenario("web-ui", "Port taken")
  )
  func portTaken() {}
}
SWIFT
  echo "$dir"
}

# expect <pass|fail> <dir> <text the output must hold> <description>
expect() {
  local out status=0
  out="$("$script" --root "$2" 2>&1)" || status=$?
  if [[ "$1" == pass && $status -ne 0 ]] || [[ "$1" == fail && $status -eq 0 ]]; then
    echo "FAIL: $4 (exit $status)"
    echo "$out"
    failures=$((failures + 1))
  elif [[ -n "$3" && "$out" != *"$3"* ]]; then
    echo "FAIL: $4: output lacks '$3'"
    echo "$out"
    failures=$((failures + 1))
  fi
}

d="$(fixture clean)"
expect pass "$d" "2 scenarios, all with a test" "every scenario has a test, even one on its own lines"

d="$(fixture untested)"
sed -i.bak 's/Port taken/Something else/' "$d/Tests/LuthorDomainTests/ServeTests.swift"
expect fail "$d" "web-ui: Port taken: no test" "a scenario with no test"
expect fail "$d" "web-ui: Something else: no such scenario (Tests/LuthorDomainTests/ServeTests.swift:" "a tag with no scenario"

d="$(fixture twice)"
printf '\n#### Scenario: Serve\n- **WHEN** again\n- **THEN** twice\n' >>"$d/openspec/specs/web-ui/spec.md"
expect fail "$d" "web-ui: Serve: scenario named twice in its spec" "a scenario named twice"

d="$(fixture another-target)"
cat >"$d/Tests/LuthorStoreTests/MoreTests.swift" <<'SWIFT'
@Test("again", .scenario("web-ui", "Serve")) func again() {}
SWIFT
expect pass "$d" "all with a test" "the same scenario may be covered by several tests, in any target"

d="$(fixture commented)"
sed -i.bak 's|^  @Test("it serves".*|  // @Test("it serves", .scenario("web-ui", "Serve"))|' "$d/Tests/LuthorDomainTests/ServeTests.swift"
expect fail "$d" "web-ui: Serve: no test" "a commented-out tag does not count"

d="$(fixture changes-not-checked)"
mkdir -p "$d/openspec/changes/add-thing/specs/web-ui"
cp "$d/openspec/specs/web-ui/spec.md" "$d/openspec/changes/add-thing/specs/web-ui/spec.md"
printf '\n#### Scenario: Proposed\n- **WHEN** x\n- **THEN** y\n' >>"$d/openspec/changes/add-thing/specs/web-ui/spec.md"
expect pass "$d" "all with a test" "scenarios of a change that is not archived are not checked"

d="$(fixture clean2)"
status=0
out="$("$script" --root "$d" --openspec no-such-openspec 2>&1)" || status=$?
if [[ $status -eq 0 || "$out" != *"npm install -g @fission-ai/openspec"* ]]; then
  echo "FAIL: a missing openspec does not say how to get it (exit $status)"
  echo "$out"
  failures=$((failures + 1))
fi

if [[ $failures -gt 0 ]]; then
  echo "check-specs: $failures failure(s)"
  exit 1
fi
echo "check-specs: all checks passed"
