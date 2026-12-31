#!/usr/bin/env bash
# The version of the working tree for the Makefile: `git describe --tags --always --dirty`, counted from the
# highest release tag (latest-version-tag.sh). Plain `git describe` picks either of two tags on one commit, so
# the app kept saying 0.35.1 with v1.0.1 on the same commit.
set -euo pipefail

tag="$(bash "$(dirname "$0")/latest-version-tag.sh")"
if [[ -n "$tag" ]]; then
  git describe --tags --always --dirty --match "$tag"
else
  git describe --tags --always --dirty
fi
