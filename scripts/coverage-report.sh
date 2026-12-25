#!/usr/bin/env bash
# Prints an `llvm-cov report` of line coverage for the package's Sources/, from the data that
# `swift test --enable-code-coverage` left behind. Tests/ and dependencies are not measured.
# Works with Xcode's toolchain on macOS and a swift.org toolchain on Linux.
#
#   coverage-report.sh
set -euo pipefail

if command -v xcrun >/dev/null 2>&1; then
  llvm_cov=(xcrun llvm-cov)
else
  llvm_cov=(llvm-cov)
fi

bin_path="$(swift build --show-bin-path)"
profdata="$(dirname "$(swift test --show-codecov-path)")/default.profdata"

# Swift 6.3 and older build one test binary for the whole package; Swift 6.4 builds one for each test target.
# A bundle is a folder on macOS; on Linux it is the binary itself, or a .so with Swift 6.4.
binaries=()
for bundle in "$bin_path"/*Tests.xctest "$bin_path"/*Tests.so; do
  name="$(basename "$bundle" .xctest)"
  if [[ -f "$bundle/Contents/MacOS/$name" ]]; then
    binaries+=("$bundle/Contents/MacOS/$name")
  elif [[ -f "$bundle" ]]; then
    binaries+=("$bundle")
  fi
done

if [[ ! -e "$profdata" || ${#binaries[@]} -eq 0 ]]; then
  echo "no coverage data in $bin_path: run 'swift test --enable-code-coverage' first" >&2
  exit 1
fi

# llvm-cov takes the first binary as it is and each further one as -object.
objects=("${binaries[0]}")
for ((i = 1; i < ${#binaries[@]}; i++)); do
  objects+=("-object=${binaries[$i]}")
done

"${llvm_cov[@]}" report "${objects[@]}" -instr-profile="$profdata" \
  -show-region-summary=false -show-branch-summary=false \
  "$PWD/Sources"
