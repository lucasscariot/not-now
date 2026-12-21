#!/usr/bin/env bash
# Captures raw App Store screens from a Debug build in demo mode.
# Usage: scripts/capture_screenshots.sh [simulator-name] [output-dir]
set -euo pipefail

SIM_NAME="${1:-iPhone 18 Pro Max}"
OUT_DIR="${2:-build/screenshots}"
BUNDLE_ID="fr.scariot.NotYet"
DERIVED="build/screenshot-derived-data"

udid="$(xcrun simctl list devices available -j | python3 -c '
import json, sys
name = sys.argv[1]
for devices in json.load(sys.stdin)["devices"].values():
    for d in devices:
        if d["name"] == name:
            print(d["udid"]); sys.exit()
sys.exit("simulator not found: " + name)' "$SIM_NAME")"

xcodebuild -project NotYet.xcodeproj -scheme NotYet -configuration Debug \
  -destination "id=$udid" -derivedDataPath "$DERIVED" build -quiet

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
# en_US gives "9:41" and 12-hour times; skip the swipe-typing tutorial.
xcrun simctl spawn "$udid" defaults write -g AppleLocale en_US
xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array en
xcrun simctl spawn "$udid" defaults write com.apple.Preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl status_bar "$udid" override --time "9:41" --dataNetwork wifi \
  --wifiBars 3 --cellularBars 4 --batteryState charged --batteryLevel 100
xcrun simctl install "$udid" "$DERIVED/Build/Products/Debug-iphonesimulator/NotYet.app"
mkdir -p "$OUT_DIR"

shot() {
  local name="$1"; shift
  xcrun simctl terminate "$udid" "$BUNDLE_ID" 2>/dev/null || true
  xcrun simctl launch "$udid" "$BUNDLE_ID" -NotYetDemo YES "$@" >/dev/null
  sleep 5
  xcrun simctl io "$udid" screenshot --type=png "$OUT_DIR/$name.png" 2>/dev/null
  echo "captured $OUT_DIR/$name.png"
}

xcrun simctl ui "$udid" appearance light
shot home
shot new -NotYetDemoNewPurchase YES
shot detail -NotYetDemoDetail YES
shot allitems -NotYetDemoTab allItems
xcrun simctl ui "$udid" appearance dark
shot home_dark
xcrun simctl ui "$udid" appearance light
xcrun simctl status_bar "$udid" clear
