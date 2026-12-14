#!/usr/bin/env bash
# Check the project file and formatting, build the app, and run its tests in the Simulator.
#   scripts/shared/check.sh
# Run it before pushing. To fix the formatting:
#   xcrun swift-format format --in-place --recursive EOCAlert EOCAlertTests
#
# ALSO RUN BY CI (.github/workflows/ci.yml): keep it working without
# Config/Local.xcconfig. Scripts for your computer only go in scripts/ instead.
set -euo pipefail
cd "$(dirname "$0")/../.."

# Another Simulator: SIMULATOR="iPhone Air" scripts/shared/check.sh
SIMULATOR="${SIMULATOR:-iPhone 17}"

# Picking a team in Xcode's Signing screen writes it into the shared project.
if grep -n "DEVELOPMENT_TEAM" EOCAlert.xcodeproj/project.pbxproj; then
  echo "Your Apple team ID is in the project file. Remove the lines above, and set" >&2
  echo "DEVELOPMENT_TEAM in Config/Local.xcconfig instead (Git ignores that file)." >&2
  exit 1
fi

(set -x; xcrun swift-format lint --strict --recursive EOCAlert EOCAlertTests)
(set -x; xcodebuild test -quiet \
  -project EOCAlert.xcodeproj -scheme EOCAlert \
  -destination "platform=iOS Simulator,name=$SIMULATOR" \
  -derivedDataPath build)
echo "All checks passed."
