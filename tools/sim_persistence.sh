#!/bin/bash
# Reinstall check on a simulator: progress saved by one install must still be there after the app is
# installed again over it (what happens on the weekly refresh from his Mac).
set -euo pipefail
APP="$1"          # path to WhereWasI.app built for the simulator
DEVICE="$2"       # simulator id
BUNDLE="com.screenersbear.wherewasi"
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl install "$DEVICE" "$APP"
xcrun simctl launch "$DEVICE" "$BUNDLE" -uiTest -seedDemoProgress
sleep 6
xcrun simctl terminate "$DEVICE" "$BUNDLE" || true
DATA="$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data)"
grep -q '"river-2"' "$DATA/Documents/progress.json"
echo "Saved before reinstall: yes"
xcrun simctl install "$DEVICE" "$APP"
xcrun simctl launch "$DEVICE" "$BUNDLE" -uiTest
sleep 6
xcrun simctl terminate "$DEVICE" "$BUNDLE" || true
DATA="$(xcrun simctl get_app_container "$DEVICE" "$BUNDLE" data)"
grep -q '"river-2"' "$DATA/Documents/progress.json"
ls "$DATA/Documents/Backups/" | grep -q '^progress-'
echo "Progress kept after reinstall: yes (with a backup copy)"
