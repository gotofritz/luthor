#!/usr/bin/env bash
# Prints the highest release tag (vX.Y.Z) in the history of HEAD, or nothing if there is none. The release
# workflow works out the next version from it. `git describe` is not used: with two tags on one commit it
# picks either, which once left releases counting on from v0.35.0 with v1.0.0 on the same commit.
set -euo pipefail

git tag --merged HEAD --list 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname |
  grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -1 || true
