#!/bin/bash
# Where Was I: put the app on your iPhone from your Mac.
# Plug the iPhone in with its cable, then double-click this file (or run: bash Setup.command).
# Run it again about once a week: free Apple ID installs stop opening after 7 days.
# Your progress is kept: this installs over the app, it never deletes it.
set -euo pipefail
cd "$(dirname "$0")"
say() { printf '\n== %s\n' "$1"; }

# Flags were taken out of the app. Clear what an older version kept: the key in this Mac's keychain
# and any copy of it in this folder or the build.
security delete-generic-password -s "where-was-i-flag-key" -a "$USER" >/dev/null 2>&1 || true
rm -f Packs/flag-key
find build -name flag-key -delete 2>/dev/null || true

say "Getting the latest app and game packs"
git pull --ff-only || echo "Couldn't get the latest app (no connection?). Going on with the copy on this Mac."
PACKS="$HOME/Developer/where-was-i-packs"
if [ ! -d "$PACKS/.git" ]; then
  git clone https://github.com/screenersbear/where-was-i-packs.git "$PACKS"
else
  git -C "$PACKS" pull --ff-only || echo "Couldn't get the latest packs (no connection?). Going on with the copy on this Mac."
fi

say "Checking the packs before they go on the phone"
for pack in "$PACKS"/*/pack.json; do
  dir="$(dirname "$pack")"
  python3 tools/check_pack.py "$pack" "$PACKS/checks/spots-$(basename "$dir").json"
done
python3 tools/check_offline.py

say "Fetching game pictures for your copy (kept on this Mac, never in a public repo)"
for pack in "$PACKS"/*/pack.json; do
  python3 "$PACKS/tools/fetch_art.py" "$(dirname "$pack")" || echo "Some pictures couldn't be fetched. The app draws its own cover instead."
done

say "Copying the packs into the app"
for dir in "$PACKS"/*/; do
  name="$(basename "$dir")"
  [ -f "$dir/pack.json" ] || continue
  rm -rf "Packs/$name"
  cp -R "$dir" "Packs/$name"
done

say "Finding your free Apple ID team"
if [ -f .team ]; then
  TEAM="$(cat .team)"
else
  TEAM="$(python3 tools/find_team.py || true)"
  if [ -z "$TEAM" ]; then
    echo "Open Xcode > Settings > Accounts, add your Apple ID, and wait until it shows (Personal Team)."
    echo "Then quit Xcode and run this again."
    exit 1
  fi
  echo "$TEAM" > .team
fi
BUNDLE="$(cat .bundle 2>/dev/null || echo "com.screenersbear.wherewasi")"
echo "Team $TEAM, app id $BUNDLE"

say "Finding your iPhone"
xcrun devicectl list devices --json-output /tmp/wherewasi-devices.json >/dev/null
read -r UDID < <(python3 - <<'PY'
import json
devices = json.load(open("/tmp/wherewasi-devices.json"))["result"]["devices"]
phones = [d for d in devices if d.get("hardwareProperties", {}).get("deviceType") == "iPhone"
          and d.get("connectionProperties", {}).get("tunnelState") != "unavailable"]
print(phones[0]["hardwareProperties"]["udid"] if phones else "")
PY
)
if [ -z "$UDID" ]; then
  echo "No iPhone found. Plug it in, unlock it, tap Trust if it asks, then run this again."
  exit 1
fi

say "Building (a few minutes the first time)"
mkdir -p build
build_app() {
  xcodebuild -project WhereWasI.xcodeproj -scheme WhereWasI -configuration Release \
    -destination "id=$UDID" -derivedDataPath build/device -allowProvisioningUpdates \
    -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM="$TEAM" PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE" \
    build > build/device.log 2>&1
}
if ! build_app; then
  if grep -qiE "bundle identifier|cannot be registered|is not available" build/device.log && [ ! -f .bundle ]; then
    # Free Apple IDs need an app id nobody else has taken. Pick one of our own once and keep it.
    BUNDLE="com.screenersbear.wherewasi.$(LC_ALL=C tr -dc 'a-z0-9' < /dev/urandom | head -c 6)"
    echo "$BUNDLE" > .bundle
    echo "That app id was taken, trying $BUNDLE"
    build_app && BUILT=1
  fi
  if [ -z "${BUILT:-}" ]; then
    grep -E "error:" build/device.log | head -40
    if grep -qiE "maximum number of apps|limit of 3" build/device.log; then
      echo "A free Apple ID can only have 3 apps of your own on the phone. Delete one you don't use, then run this again."
    elif grep -qiE "developer mode" build/device.log; then
      echo "Turn on Developer Mode on the iPhone (Settings > Privacy & Security), let it restart, then run this again."
    fi
    echo "The build stopped. The full log is in build/device.log."
    exit 1
  fi
fi

say "Installing on your iPhone"
xcrun devicectl device install app --device "$UDID" build/device/Build/Products/Release-iphoneos/WhereWasI.app
echo
echo "Done. Where Was I is on your phone, and your progress is where you left it."
echo "First time only: on the iPhone open Settings > General > VPN & Device Management, tap your Apple ID and Trust."
