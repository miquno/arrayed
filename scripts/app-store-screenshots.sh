#!/bin/bash
# Takes the screenshots for the App Store in demo mode, in English and German.
# Usage: scripts/app-store-screenshots.sh
# Creates its own simulators and deletes them afterwards.
set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
out="$repo/scratch/app-store"
derived="$repo/build/AppStoreScreenshots"
rm -rf "$out"
mkdir -p "$out"

simulator=""
delete_simulator() {
    [ -n "$simulator" ] || return 0
    xcrun simctl shutdown "$simulator" 2> /dev/null || true
    xcrun simctl delete "$simulator"
    simulator=""
}
trap delete_simulator EXIT

echo "Building"
xcodebuild build-for-testing -project "$repo/Arrayed.xcodeproj" -scheme Arrayed \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$derived" \
    -only-testing:ArrayedUITests -quiet
tests="$(find "$derived/Build/Products" -maxdepth 1 -name '*.xctestrun')"

for device in "iphone iPhone-18-Pro" "ipad iPad-Pro-13-inch-M5-12GB"; do
    read -r name type <<< "$device"
    for locale in en_US de_DE; do
        language="${locale%_*}"
        echo "Taking pictures: ${name}, ${language}"
        simulator="$(xcrun simctl create "Arrayed Screenshots" "com.apple.CoreSimulator.SimDeviceType.$type" 2> /dev/null)"
        # The language of the whole system, because the status bar of an iPad shows the date.
        preferences="$HOME/Library/Developer/CoreSimulator/Devices/$simulator/data/Library/Preferences/.GlobalPreferences.plist"
        plutil -replace AppleLanguages -json "[\"$language\"]" "$preferences"
        plutil -replace AppleLocale -string "$locale" "$preferences"
        xcrun simctl bootstatus "$simulator" -b > /dev/null
        # The usual status bar of screenshots: 9:41, full battery, full signal.
        xcrun simctl status_bar "$simulator" override --time 9:41 --batteryState charged --batteryLevel 100 \
            --dataNetwork wifi --wifiBars 3 --cellularMode active --cellularBars 4
        TEST_RUNNER_ARRAYED_SCREENSHOT_DIR="$out/$language/$name" \
            xcodebuild test-without-building -xctestrun "$tests" -destination "id=$simulator" \
            -derivedDataPath "$derived" -only-testing:ArrayedUITests/AppStoreScreenshots \
            > "$out/$name-$language.log" 2>&1 \
            || { echo "failed, see $out/$name-$language.log" >&2; exit 1; }
        delete_simulator
    done
done

find "$out" -name '*.png' | sort | while IFS= read -r picture; do
    size="$(sips -g pixelWidth -g pixelHeight "$picture" | awk '/pixel/ { printf "%s ", $2 }')"
    echo "${picture#"$repo"/}  $size"
done
