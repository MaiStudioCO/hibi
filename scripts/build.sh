#!/usr/bin/env bash
# Builds build/Hibi.app (universal: Apple silicon + Intel) and signs it.
#
#   scripts/build.sh            # release build
#   HIBI_SIGN_IDENTITY="-" scripts/build.sh   # force ad-hoc signing
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/config.sh

VERSION="$(tr -d '[:space:]' < VERSION)"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
APP="build/Hibi.app"

echo "› Compiling Hibi $VERSION ($BUILD_NUMBER)…"
# Build each architecture on its own (WhisperKit's package doesn't build with the
# combined multi-arch build system), then merge them into one universal binary.
BINS=()
# The native build system keeps each architecture in its own folder (.build/<arch>-apple-macosx);
# the newer default (swiftbuild) writes both to one folder, which breaks the lipo step below.
SWIFT_BUILD=(swift build -c release --build-system native)
for ARCH in arm64 x86_64; do
  "${SWIFT_BUILD[@]}" --arch "$ARCH"
  BIN_DIR="$("${SWIFT_BUILD[@]}" --arch "$ARCH" --show-bin-path)"
  BINS+=("$BIN_DIR/Hibi")
done
# llama.cpp (search by meaning) comes as an already-universal framework.
LLAMA_FRAMEWORK="$BIN_DIR/llama.framework"
mkdir -p build
lipo -create "${BINS[@]}" -output build/Hibi-universal

echo "› Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
mv build/Hibi-universal "$APP/Contents/MacOS/Hibi"
mkdir -p "$APP/Contents/Frameworks"
ditto "$LLAMA_FRAMEWORK" "$APP/Contents/Frameworks/llama.framework"
# Only the library is needed at run time.
rm -rf "$APP/Contents/Frameworks/llama.framework/Headers" "$APP/Contents/Frameworks/llama.framework/Modules" \
       "$APP/Contents/Frameworks/llama.framework/Versions/A/Headers" "$APP/Contents/Frameworks/llama.framework/Versions/A/Modules"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleDevelopmentRegion</key><string>en</string>
	<key>CFBundleExecutable</key><string>Hibi</string>
	<key>CFBundleIdentifier</key><string>${HIBI_BUNDLE_ID}</string>
	<key>CFBundleName</key><string>Hibi</string>
	<key>CFBundleDisplayName</key><string>Hibi</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>${VERSION}</string>
	<key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
	<key>LSMinimumSystemVersion</key><string>14.0</string>
	<key>LSApplicationCategoryType</key><string>public.app-category.lifestyle</string>
	<key>NSHighResolutionCapable</key><true/>
	<key>NSMicrophoneUsageDescription</key><string>Hibi records voice notes to your journal. Recordings stay on this Mac.</string>
	<key>NSHumanReadableCopyright</key><string>Hibi — a local journal. Fonts under the SIL Open Font License.</string>
	<key>HibiUpdateRepo</key><string>${HIBI_REPO}</string>
	<key>HibiTeamID</key><string>${HIBI_TEAM_ID}</string>
</dict>
</plist>
PLIST

# Signing: a stable identity keeps the microphone permission and keychain access
# across updates. Prefer Developer ID, then Apple Development, then ad-hoc.
IDENTITY="${HIBI_SIGN_IDENTITY:-}"
if [[ -z "$IDENTITY" ]]; then
  IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | grep -o '"Developer ID Application[^"]*"' | head -1 | tr -d '"' || true)"
fi
if [[ -z "$IDENTITY" ]]; then
  IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null | grep -o '"Apple Development[^"]*"' | head -1 | tr -d '"' || true)"
fi
IDENTITY="${IDENTITY:--}"

echo "› Signing with: $IDENTITY"
# Frameworks first, then the app around them.
if [[ "$IDENTITY" == Developer\ ID* ]]; then
  codesign --force --options runtime --timestamp --sign "$IDENTITY" "$APP/Contents/Frameworks/llama.framework"
  codesign --force --options runtime --timestamp --entitlements Resources/Hibi.entitlements --sign "$IDENTITY" "$APP"
else
  codesign --force --sign "$IDENTITY" "$APP/Contents/Frameworks/llama.framework"
  codesign --force --entitlements Resources/Hibi.entitlements --sign "$IDENTITY" "$APP"
fi
codesign --verify --deep --strict "$APP"
echo "✓ Built $APP"
