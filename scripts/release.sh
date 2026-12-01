#!/usr/bin/env bash
# Publishes a new version: bumps VERSION, builds, tags, pushes and creates a GitHub Release.
# Installed copies of Hibi see it within a few hours (or via Settings › Check now).
#
#   scripts/release.sh 1.1.0 "Search now finds photo captions"
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

NEW="${1:?Usage: scripts/release.sh <version> [notes]}"
NOTES="${2:-}"
[[ "$NEW" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version must look like 1.2.3"; exit 1; }

if [[ -n "$(git status --porcelain)" ]]; then
  echo "Commit or stash your changes first:"; git status --short; exit 1
fi
if git rev-parse "v$NEW" >/dev/null 2>&1; then echo "v$NEW already exists"; exit 1; fi

echo "$NEW" > VERSION
if [[ -n "$(git status --porcelain VERSION)" ]]; then
  git add VERSION
  git commit -m "Release $NEW"
fi

scripts/build.sh
rm -f build/Hibi.zip
ditto -c -k --sequesterRsrc --keepParent build/Hibi.app build/Hibi.zip

git tag "v$NEW"
git push
git push origin "v$NEW"
gh release create "v$NEW" build/Hibi.zip \
  --repo "$HIBI_REPO" \
  --title "Hibi $NEW" \
  --notes "${NOTES:-Hibi $NEW}"
echo "✓ Released Hibi $NEW — installed copies will offer the update."
