#!/usr/bin/env bash
# Publishes a new version: bumps VERSION, builds, notarizes, tags, pushes and creates a GitHub Release
# with two files: Hibi.dmg (the download link people click) and Hibi.zip (what the in-app updater uses).
# Installed copies of Hibi see it within a few hours (or via Settings › Check now).
#
#   scripts/release.sh 1.1.0 "Search now finds photo captions"
#
# Needs a "Developer ID Application" certificate in the keychain and notarization credentials saved once:
#   xcrun notarytool store-credentials hibi-notary --team-id 7XWWL64VJP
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

# Check signing and notarization before changing anything.
security find-identity -v -p codesigning | grep -q "Developer ID Application" || {
  echo "No Developer ID Application certificate found. Create one in Xcode › Settings › Accounts › Manage Certificates."; exit 1; }
xcrun notarytool history --keychain-profile "$HIBI_NOTARY_PROFILE" >/dev/null 2>&1 || {
  echo "Notarization credentials missing. Run: xcrun notarytool store-credentials $HIBI_NOTARY_PROFILE --team-id $HIBI_TEAM_ID"; exit 1; }

echo "$NEW" > VERSION
if [[ -n "$(git status --porcelain VERSION)" ]]; then
  git add VERSION
  git commit -m "Release $NEW"
fi

scripts/build.sh
IDENTITY="$(codesign -dvv build/Hibi.app 2>&1 | sed -n 's/^Authority=\(Developer ID Application.*\)/\1/p' | head -1)"
[[ -n "$IDENTITY" ]] || { echo "build/Hibi.app isn't signed with Developer ID"; exit 1; }

notarize() { # $1 = file to submit (zip or dmg)
  echo "› Notarizing $(basename "$1") (usually a few minutes)…"
  xcrun notarytool submit "$1" --keychain-profile "$HIBI_NOTARY_PROFILE" --wait --timeout 30m | tee build/notary.log
  grep -q "status: Accepted" build/notary.log || {
    ID="$(sed -n 's/^ *id: //p' build/notary.log | head -1)"
    [[ -n "$ID" ]] && xcrun notarytool log "$ID" --keychain-profile "$HIBI_NOTARY_PROFILE"
    echo "Notarization failed."; exit 1; }
}

# 1. The app itself: notarize, then staple the ticket so it opens even offline.
rm -f build/Hibi.zip
ditto -c -k --sequesterRsrc --keepParent build/Hibi.app build/Hibi.zip
notarize build/Hibi.zip
xcrun stapler staple build/Hibi.app
rm -f build/Hibi.zip
ditto -c -k --sequesterRsrc --keepParent build/Hibi.app build/Hibi.zip

# 2. The disk image people download: Hibi plus a shortcut to Applications to drag it onto.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto build/Hibi.app "$STAGE/Hibi.app"
ln -s /Applications "$STAGE/Applications"
rm -f build/Hibi.dmg
hdiutil create -volname "Hibi" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov build/Hibi.dmg >/dev/null
codesign --force --timestamp --sign "$IDENTITY" build/Hibi.dmg
notarize build/Hibi.dmg
xcrun stapler staple build/Hibi.dmg
spctl --assess --type open --context context:primary-signature -v build/Hibi.dmg

git tag "v$NEW"
git push
git push origin "v$NEW"
gh release create "v$NEW" build/Hibi.dmg build/Hibi.zip \
  --repo "$HIBI_REPO" \
  --title "Hibi $NEW" \
  --notes "${NOTES:-Hibi $NEW}"
echo "✓ Released Hibi $NEW — installed copies will offer the update."
echo "  Download link: https://github.com/$HIBI_REPO/releases/latest/download/Hibi.dmg"
