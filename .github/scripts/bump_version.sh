#!/usr/bin/env bash
# Set pubspec.yaml's version for a release branch.
#
#   usage: bump_version.sh <branch> <pubspec.yaml> <build number>
#
# <branch> must be "release/vX.Y.Z", "release/VX.Y.Z" or "release/X.Y.Z" (an
# optional "refs/heads/" prefix is accepted). The "version: A.B.C+M" line in
# pubspec.yaml is rewritten to "version: X.Y.Z+<build number>".
#
# CI passes github.run_number + BUILD_NUMBER_OFFSET as the build number, so it
# goes up with every release run and never depends on what a branch's
# pubspec.yaml happens to contain. The rules:
#
#   - pubspec already says X.Y.Z+<build number>  -> nothing to do (changed=false;
#     this is a re-run of the same workflow run)
#   - M < <build number>                         -> rewrite (changed=true)
#   - M >= <build number> otherwise              -> fail: that build number may
#     already be in a store (Play and App Store Connect reject reused build
#     numbers). Raise BUILD_NUMBER_OFFSET so run number + offset > M.
#
# The version name (X.Y.Z) becomes Android versionName and iOS
# CFBundleShortVersionString; the build number becomes versionCode and
# CFBundleVersion.
#
# Prints the new version on stdout. When $GITHUB_OUTPUT is set, it also writes
# version=, version_name=, build_number= and changed= to it.
# Exits non-zero (and leaves the file untouched) on any invalid input.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

BRANCH="${1:-}"
PUBSPEC="${2:-}"
BUILD="${3:-}"
[ -n "$BRANCH" ] && [ -n "$PUBSPEC" ] && [ -n "$BUILD" ] \
  || die "usage: $0 <release/vX.Y.Z branch> <pubspec.yaml> <build number>"
BRANCH="${BRANCH#refs/heads/}"
[[ "$BUILD" =~ ^[1-9][0-9]*$ ]] || die "build number '$BUILD' is not a positive integer"
# Android's versionCode must stay below 2100000000.
[ "${#BUILD}" -le 10 ] && [ "$BUILD" -lt 2100000000 ] || die "build number $BUILD is too large for Android"

# X.Y.Z, no leading zeros (except a bare 0), nothing before or after.
SEMVER_RE='^release/[Vv]?(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$'
[[ "$BRANCH" =~ $SEMVER_RE ]] \
  || die "branch '$BRANCH' is not a release branch: expected release/vX.Y.Z or release/X.Y.Z (e.g. release/v1.2.3)"
VERSION_NAME="${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.${BASH_REMATCH[3]}"

[ -f "$PUBSPEC" ] || die "$PUBSPEC not found"

count="$(grep -cE '^version:' "$PUBSPEC" || true)"
[ "$count" = "1" ] || die "expected exactly one top-level 'version:' line in $PUBSPEC, found $count"

line="$(grep -E '^version:' "$PUBSPEC")"
LINE_RE='^version:[[:space:]]*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)[[:space:]]*(#.*)?$'
[[ "$line" =~ $LINE_RE ]] || die "cannot read a build number from '$line' (expected version: A.B.C+N)"
CURRENT_NAME="${BASH_REMATCH[1]}"
CURRENT_BUILD=$((10#${BASH_REMATCH[2]}))

NEW_VERSION="${VERSION_NAME}+${BUILD}"
CHANGED=true
if [ "$CURRENT_NAME" = "$VERSION_NAME" ] && [ "$CURRENT_BUILD" -eq "$BUILD" ]; then
  CHANGED=false
elif [ "$CURRENT_BUILD" -ge "$BUILD" ]; then
  die "pubspec.yaml already has build number $CURRENT_BUILD (version $CURRENT_NAME), which is >= the new build number $BUILD. Build numbers must only go up: raise the BUILD_NUMBER_OFFSET repository variable by at least $((CURRENT_BUILD - BUILD + 1)) and run the workflow again."
fi

if [ "$CHANGED" = true ]; then
  tmp="$(mktemp)"
  trap 'rm -f "$tmp"' EXIT
  awk -v v="$NEW_VERSION" '
    /^version:/ { print "version: " v; next }
    { print }
  ' "$PUBSPEC" > "$tmp"
  cat "$tmp" > "$PUBSPEC"
fi

if [ -n "${GITHUB_OUTPUT:-}" ]; then
  {
    echo "version=$NEW_VERSION"
    echo "version_name=$VERSION_NAME"
    echo "build_number=$BUILD"
    echo "changed=$CHANGED"
  } >> "$GITHUB_OUTPUT"
fi

echo "$NEW_VERSION"
