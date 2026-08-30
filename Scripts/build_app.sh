#!/bin/bash
# Builds Still Here.app from the SwiftPM target and assembles a real bundle.
#
# This is the development / local-testing path. Shipping to the App Store goes
# through the Xcode project in Xcode/ — see AppStore/SUBMISSION.md.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-release}"
UNIVERSAL="${2:-}"
APP="$ROOT/build/Still Here.app"

cd "$ROOT"
if [ "$UNIVERSAL" = "--universal" ]; then
  # Matches what the Xcode archive produces (ARCHS_STANDARD on macOS is
  # arm64 + x86_64). SwiftPM needs full Xcode for this, not Command Line Tools.
  if [ ! -x "/Library/Developer/SharedFrameworks/XCBuild.framework/Versions/A/Support/xcbuild" ]; then
    echo "✗ --universal needs full Xcode (this machine has Command Line Tools only)."
    echo "  Install Xcode and run: sudo xcode-select -s /Applications/Xcode.app"
    echo "  Or drop --universal — the App Store build from Xcode/ is universal either way."
    exit 1
  fi
  echo "→ Compiling ($CONFIG, universal)…"
  swift build -c "$CONFIG" --arch arm64 --arch x86_64
  BIN="$(swift build -c "$CONFIG" --arch arm64 --arch x86_64 --show-bin-path)/StillHere"
else
  echo "→ Compiling ($CONFIG, host architecture)…"
  swift build -c "$CONFIG"
  BIN="$ROOT/.build/$CONFIG/StillHere"
fi

echo "→ Assembling bundle…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN"                    "$APP/Contents/MacOS/StillHere"
cp "$ROOT/App/Info.plist"    "$APP/Contents/Info.plist"
cp "$ROOT/App/PkgInfo"       "$APP/Contents/PkgInfo"
cp "$ROOT/App/AppIcon.icns"  "$APP/Contents/Resources/AppIcon.icns"

echo "→ Signing (ad-hoc, local testing only)…"
# A real submission is signed by Xcode with a "3rd Party Mac Developer
# Application" identity and the sandbox entitlement.
codesign --force --deep --sign - \
  --entitlements "$ROOT/App/StillHere-DeveloperID.entitlements" \
  "$APP" 2>/dev/null

echo "✓ Built: $APP  ($(lipo -archs "$APP/Contents/MacOS/StillHere"))"
