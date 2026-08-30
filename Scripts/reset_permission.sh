#!/bin/bash
# Clears the Accessibility grant for Still Here so macOS will prompt fresh.
#
# Why you need this locally: development builds are signed ad-hoc, and an
# ad-hoc signature's hash changes with every rebuild. macOS ties the grant to
# that hash, so after a rebuild the entry still shows in System Settings with
# its switch on, while the permission no longer applies to the new binary.
#
# Shipping builds are signed with a stable Developer ID or App Store identity,
# so real users never hit this.
set -euo pipefail

BUNDLE_ID="com.rajatharne.stillhere"

pkill -f "Still Here.app/Contents/MacOS/StillHere" 2>/dev/null || true
tccutil reset Accessibility "$BUNDLE_ID"
echo "✓ Cleared. Relaunch and grant it again when prompted."
