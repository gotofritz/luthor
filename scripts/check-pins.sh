#!/usr/bin/env bash
# Fails unless what a build depends on is pinned, so CI cannot break without a change in the repo:
# every GitHub Action by commit SHA, the Linux container by digest, Dependabot watching Swift and Actions,
# the SwiftLint download by checksum, OpenSpec by exact version, the Xcode major version, and secret scanning set
# in Terraform.
#
#   check-pins.sh [repo-root]
set -uo pipefail

root="${1:-$(dirname "$0")/..}"
failures=0

fail() {
  echo "check-pins: $*" >&2
  failures=$((failures + 1))
}

# Every `uses:` of a workflow is owner/repo@<40 hex> (a local ./ action is exempt). A trailing comment
# names the version, for people and for Dependabot.
for file in "$root"/.github/workflows/*.yml; do
  while IFS= read -r line; do
    ref="$(sed -E 's/^[[:space:]-]*uses:[[:space:]]*//; s/[[:space:]]*#.*$//' <<<"$line")"
    [[ "$ref" == ./* ]] && continue
    [[ "$ref" =~ ^[A-Za-z0-9._-]+/[A-Za-z0-9._/-]+@[0-9a-f]{40}$ ]] \
      || fail "$(basename "$file"): '$ref' is not pinned to a commit SHA"
  done < <(grep -E '^[[:space:]-]*uses:' "$file" || true)

  # `container: image` (or `image:` under it) is image@sha256:<64 hex>.
  while IFS= read -r line; do
    image="$(sed -E 's/^[[:space:]-]*(container|image):[[:space:]]*//; s/[[:space:]]*#.*$//' <<<"$line")"
    [[ "$image" =~ @sha256:[0-9a-f]{64}$ ]] \
      || fail "$(basename "$file"): container '$image' has no sha256 digest"
  done < <(grep -E '^[[:space:]]*(container|image):[[:space:]]*[^[:space:]]' "$file" || true)
done

# OpenSpec (it reads the specs `make specs` checks) is installed by an exact version, not a range or a tag.
while IFS= read -r line; do
  [[ "$line" =~ @fission-ai/openspec@[0-9]+\.[0-9]+\.[0-9]+([[:space:]]|$) ]] \
    || fail "an OpenSpec install is not pinned to an exact version: '$line'"
done < <(grep -hE 'npm[[:space:]]+(install|i)[^#]*@fission-ai/openspec' "$root"/.github/workflows/*.yml || true)

dependabot="$root/.github/dependabot.yml"
if [[ ! -f "$dependabot" ]]; then
  fail ".github/dependabot.yml is missing"
else
  for ecosystem in swift github-actions; do
    grep -Eq "package-ecosystem:[[:space:]]*[\"']?$ecosystem[\"']?[[:space:]]*$" "$dependabot" \
      || fail "dependabot.yml does not watch $ecosystem"
  done
fi

for name in SWIFTLINT_SHA256_LINUX SWIFTLINT_SHA256_MACOS; do
  grep -Eq "^$name[[:space:]]*:=[[:space:]]*[0-9a-f]{64}[[:space:]]*$" "$root/mk/swift.mk" \
    || fail "mk/swift.mk: $name is not a sha256"
done

[[ -f "$root/.xcode-version" ]] || fail ".xcode-version is missing"

for setting in secret_scanning secret_scanning_push_protection; do
  # The file on one line, so the block's lines can be matched together (no grep -P on macOS).
  tr '\n' ' ' <"$root/infra/modules/repository/main.tf" \
    | grep -Eq "$setting[[:space:]]*\{[[:space:]]*status[[:space:]]*=[[:space:]]*\"enabled\"" \
    || fail "infra/modules/repository/main.tf: $setting is not enabled"
done

((failures == 0)) && echo "check-pins: all pinned"
exit $((failures > 0))
