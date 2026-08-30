#!/bin/bash
# Redraws the app icon at every size and rebuilds AppIcon.icns and the
# asset catalogue. Run after changing Scripts/make_icon.swift.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ICONSET="$ROOT/App/StillHere.iconset"

rm -rf "$ICONSET" && mkdir -p "$ICONSET"
swift "$ROOT/Scripts/make_icon.swift" "$ICONSET"
iconutil -c icns "$ICONSET" -o "$ROOT/App/AppIcon.icns"

# Mirror the PNGs into the asset catalogue the Xcode target builds from.
cp "$ICONSET"/*.png "$ROOT/App/Assets.xcassets/AppIcon.appiconset/"

echo "✓ App/AppIcon.icns, App/Assets.xcassets, App/marketing-1024.png"
