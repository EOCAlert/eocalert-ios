#!/usr/bin/env bash
# Check the project file and formatting, build the app, and run its tests in the Simulator.
#   scripts/shared/check.sh
# Run it before pushing. To fix the formatting:
#   xcrun swift-format format --in-place --recursive EOCAlert EOCAlertTests
#
# ALSO RUN BY CI (.github/workflows/ci.yml): keep it working without
# the local-ios folder. Scripts for your computer only go in scripts/ instead.

# set: how bash runs this script.
#   -e            stop at the first command that fails
#   -u            treat an unset variable as a mistake, and stop
#   -o pipefail   a pipeline fails if any command in it fails
set -euo pipefail
cd "$(dirname "$0")/../.."

# Another Simulator: SIMULATOR="iPhone Air" scripts/shared/check.sh
SIMULATOR="${SIMULATOR:-iPhone 17}"

# Picking a team in Xcode's Signing screen writes it into the shared project.
# grep: look for it there.
#   -n   show the line numbers, so the lines are easy to find and remove
if grep -n "DEVELOPMENT_TEAM" EOCAlert.xcodeproj/project.pbxproj; then
  echo "Your Apple team ID is in the project file. Remove the lines above, and set" >&2
  echo "DEVELOPMENT_TEAM in local-ios/Settings.xcconfig instead (Git ignores that folder)." >&2
  exit 1
fi

# xcrun swift-format lint: report formatting that doesn't follow the rules.
#   --strict                 count warnings as failures
#   --recursive              every file in these folders
#   EOCAlert EOCAlertTests   the app's and the tests' folders
# ( ... ): a subshell, so the setting inside it ends with it.
#   set -x   show the command before running it
(set -x; xcrun swift-format lint --strict --recursive EOCAlert EOCAlertTests)

# xcodebuild test: build the app, and run its tests in the Simulator.
#   -quiet                   print only warnings and errors
#   -project                 the Xcode project
#   -scheme EOCAlert         what to build and test
#   -destination             which Simulator to run on
#   -derivedDataPath build   keep the build in ./build, not Xcode's shared folder
(set -x; xcodebuild test -quiet \
  -project EOCAlert.xcodeproj -scheme EOCAlert \
  -destination "platform=iOS Simulator,name=$SIMULATOR" \
  -derivedDataPath build)
echo "All checks passed."
