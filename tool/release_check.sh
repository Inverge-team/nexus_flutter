#!/usr/bin/env bash
# Is there something to release, and is it ready? Used by tag-release.yml (on
# main) and release-check.yml (on pull requests into main), so a merge can
# never again finish green without publishing the code it carries.
#
#   tool/release_check.sh [ref]      # ref = the commit to check (default HEAD)
#
# Prints and writes to $GITHUB_OUTPUT (when set) `result=`:
#   release   pubspec's version has no v<version> tag yet, and CHANGELOG.md has
#             its `## <version>` section (and no `## Unreleased` above it)
#   nothing   the version is already released and no package code changed
#             since its tag (README / docs / CI only)
# and exits 1 with an explanation when:
#   - package code (lib/, android/, ios/, macos/, linux/, windows/, pubspec.yaml)
#     changed since the released tag but the version wasn't bumped
#   - the new version has no CHANGELOG section, or it is still "Unreleased"
# Needs the tags fetched (actions/checkout: fetch-depth 0).
set -euo pipefail
REF="${1:-HEAD}"
cd "$(dirname "$0")/.."

out() { echo "result=$1"; [ -n "${GITHUB_OUTPUT:-}" ] && echo "result=$1" >> "$GITHUB_OUTPUT"; return 0; }
fail() { echo "::error::$1"; exit 1; }

VERSION=$(git show "$REF:pubspec.yaml" | grep -E '^version:' | head -1 | awk '{print $2}' | tr -d "'\"")
[ -n "$VERSION" ] || fail "No version: in pubspec.yaml."
TAG="v$VERSION"
echo "version=$VERSION"
[ -n "${GITHUB_OUTPUT:-}" ] && echo "version=$VERSION" >> "$GITHUB_OUTPUT"

if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  CHANGED=$(git diff --name-only "$TAG" "$REF" -- lib android ios macos linux windows pubspec.yaml || true)
  if [ -n "$CHANGED" ]; then
    echo "Package files changed since $TAG:"
    echo "$CHANGED" | sed 's/^/  /' | head -30
    fail "The package changed since $TAG, but pubspec.yaml still says $VERSION, so nothing would be published. On dev run: dart run tool/release.dart patch|minor|major — it bumps the version and turns CHANGELOG's Unreleased section into it — then merge again."
  fi
  echo "::notice::$TAG is already released and no package code changed since — nothing to publish."
  out nothing
  exit 0
fi

CHANGELOG=$(git show "$REF:CHANGELOG.md")
# Here-strings, not `echo … | grep`: with pipefail, grep stopping early (-m1 / -q) breaks echo's pipe on a long
# CHANGELOG and fails the check although the heading is there (1.19.0's first tag run).
FIRST=$(grep -m1 -E '^## ' <<<"$CHANGELOG" || true)
[ "$FIRST" != "## Unreleased" ] || fail "CHANGELOG.md still starts with '## Unreleased'. Rename it to '## $VERSION' (dart run tool/release.dart does it)."
grep -qxF "## $VERSION" <<<"$CHANGELOG" || fail "CHANGELOG.md has no '## $VERSION' section for the new version."
echo "::notice::Ready to release $VERSION."
out release
