#!/bin/bash
# Regenerates the App Store screenshots from the real shipping views.
#
# The renderer lives in Sources/StillHere/Debug and is compiled only under the
# STILLHERE_SHOTS flag, which Package.swift sets for debug builds and the Xcode
# target never sets. Nothing here reaches the App Store binary.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

swift build
./.build/debug/StillHere --render-shots "$ROOT/AppStore/screenshots"

echo
echo "2880×1800, the largest size the Mac App Store accepts:"
for f in "$ROOT"/AppStore/screenshots/*.png; do
  printf "  %-24s %s\n" "$(basename "$f")" "$(sips -g pixelWidth -g pixelHeight "$f" | tail -2 | tr -d ' \n' | sed 's/pixelWidth:/w=/;s/pixelHeight:/ h=/')"
done
