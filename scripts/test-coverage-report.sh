#!/usr/bin/env bash
# Tests for mk/swift/coverage-report.sh, with a fake `swift` and `llvm-cov`: which test binaries it reads for each
# way a toolchain lays out its build. Run: scripts/test-coverage-report.sh
set -uo pipefail

script="$PWD/$(dirname "$0")/../mk/swift/coverage-report.sh"
failures=0
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

mkdir "$tmp/tools"
cat >"$tmp/tools/swift" <<'FAKE'
#!/usr/bin/env bash
case "$*" in
  "build --show-bin-path") echo "$FAKE_BUILD" ;;
  "test --show-codecov-path") echo "$FAKE_BUILD/codecov/Luthor.json" ;;
  *) exit 1 ;;
esac
FAKE
# Prints the binaries it was given, relative to the build folder. xcrun runs the tool named first, as on a Mac.
cat >"$tmp/tools/llvm-cov" <<'FAKE'
#!/usr/bin/env bash
[[ "$1" == llvm-cov ]] && shift
[[ "$1" == report ]] && shift
printf '%s\n' "$@" | sed -n -e "s|^-object=||" -e "s|^$FAKE_BUILD/||p"
FAKE
cp "$tmp/tools/llvm-cov" "$tmp/tools/xcrun"
chmod +x "$tmp/tools/"*

# build <name> <binary>...: a build folder with coverage data and these files.
build() {
  local dir="$tmp/$1" file
  shift
  mkdir -p "$dir/codecov"
  touch "$dir/codecov/default.profdata"
  for file in "$@"; do
    mkdir -p "$dir/$(dirname "$file")"
    touch "$dir/$file"
  done
}

run() {
  FAKE_BUILD="$tmp/$1" PATH="$tmp/tools:$PATH" "$script" 2>/dev/null
}

expect() {
  local name="$1" want got
  shift
  want="$(printf '%s\n' "$@")"
  got="$(run "$name")"
  if [[ "$got" != "$want" ]]; then
    printf 'FAIL: %s: expected\n%s\ngot\n%s\n' "$name" "$want" "$got"
    failures=$((failures + 1))
  fi
}

# Swift 6.3 and older: one binary for the whole package.
build old-mac LuthorPackageTests.xctest/Contents/MacOS/LuthorPackageTests
expect old-mac LuthorPackageTests.xctest/Contents/MacOS/LuthorPackageTests
build old-linux LuthorPackageTests.xctest
expect old-linux LuthorPackageTests.xctest

# Swift 6.4 and newer: one for each test target.
build new-mac ATests.xctest/Contents/MacOS/ATests BTests.xctest/Contents/MacOS/BTests
expect new-mac ATests.xctest/Contents/MacOS/ATests BTests.xctest/Contents/MacOS/BTests
build new-linux ATests.so BTests.so Other.so
expect new-linux ATests.so BTests.so

# No test binary, or no coverage data, is an error.
build no-binary
build no-data ATests.so
rm "$tmp/no-data/codecov/default.profdata"
for name in no-binary no-data; do
  if run "$name" >/dev/null; then
    echo "FAIL: $name: expected an error"
    failures=$((failures + 1))
  fi
done

if ((failures > 0)); then
  echo "$failures check(s) failed"
  exit 1
fi
echo "coverage-report: all checks passed"
