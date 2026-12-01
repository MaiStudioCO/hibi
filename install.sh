#!/bin/bash
# Installs (or reinstalls) the latest Hibi into Applications.
#
#   curl -fsSL https://raw.githubusercontent.com/MaiStudioCO/hibi/main/install.sh | bash
#
# Your journal lives in ~/Library/Application Support/Hibi and is never touched by this.
set -euo pipefail
REPO="${HIBI_REPO:-MaiStudioCO/hibi}"
URL="https://github.com/$REPO/releases/latest/download/Hibi.zip"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading Hibi…"
curl -fL --progress-bar "$URL" -o "$TMP/Hibi.zip"
ditto -x -k "$TMP/Hibi.zip" "$TMP"

DEST="/Applications"
[[ -w "$DEST" ]] || { DEST="$HOME/Applications"; mkdir -p "$DEST"; }

if pgrep -xq Hibi; then
  echo "Closing Hibi…"
  osascript -e 'quit app "Hibi"' >/dev/null 2>&1 || true
  sleep 2
fi

rm -rf "$DEST/Hibi.app"
mv "$TMP/Hibi.app" "$DEST/Hibi.app"
xattr -dr com.apple.quarantine "$DEST/Hibi.app" 2>/dev/null || true

echo "Hibi is installed in $DEST. Opening it now."
echo "From now on Hibi updates itself — look for “Hibi … is ready” in the sidebar."
open "$DEST/Hibi.app"
