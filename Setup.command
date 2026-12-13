#!/bin/bash
# Where Was I: put the app on your iPhone from your Mac.
# Plug the iPhone in with its cable, then double-click this file (or run: bash Setup.command).
# Run it again about once a week: free Apple ID installs stop opening after 7 days.
# Your progress is kept: this installs over the app, it never deletes it.
# New GitHub key for flags: bash Setup.command --new-flag-key
set -euo pipefail
cd "$(dirname "$0")"
say() { printf '\n== %s\n' "$1"; }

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

say "GitHub key for flags"
# Kept in this Mac's keychain only. It goes into the app at build time and is removed from the folder after.
KEY_SERVICE="where-was-i-flag-key"
# Clear any key left by an earlier run, and make sure no copy is left behind however this run ends.
forget_key_copies() { rm -f Packs/flag-key; find build -name flag-key -delete 2>/dev/null || true; }
forget_key_copies
if [ "${1:-}" = "--new-flag-key" ]; then
  security delete-generic-password -s "$KEY_SERVICE" -a "$USER" >/dev/null 2>&1 || true
fi
if ! security find-generic-password -s "$KEY_SERVICE" -a "$USER" >/dev/null 2>&1; then
  echo "Flags file themselves on GitHub with a key that can only file issues in your packs repo."
  echo "Paste the key when asked (nothing shows as you paste), press Return, then paste it again."
  echo "To skip for now, press Return twice: flags will open GitHub for you instead."
  security add-generic-password -s "$KEY_SERVICE" -a "$USER" -l "Where Was I flags" -w || true
fi
FLAG_KEY="$(security find-generic-password -s "$KEY_SERVICE" -a "$USER" -w 2>/dev/null || true)"
if [ -z "$FLAG_KEY" ]; then
  security delete-generic-password -s "$KEY_SERVICE" -a "$USER" >/dev/null 2>&1 || true
  echo "No key, so flags will open GitHub for you. Run this again any time to add one."
else
  # printf is built into bash, so the key never shows in the list of running programs.
  ANSWER="$(printf 'header = "Authorization: Bearer %s"\n' "$FLAG_KEY" | curl -s -o /dev/null -w '%{http_code}' -K - \
    "https://api.github.com/repos/screenersbear/where-was-i-packs/issues?per_page=1" || true)"
  case "$ANSWER" in
    200) echo "The key works: flags will file themselves." ;;
    401) echo "GitHub says this key doesn't work (it may have run out). Make a new one, then run: bash Setup.command --new-flag-key" ;;
    403|404) echo "This key can't reach the where-was-i-packs repo. Make one for that repo, then run: bash Setup.command --new-flag-key" ;;
    *) echo "Couldn't check the key with GitHub just now (no connection?). It goes in anyway." ;;
  esac
  trap forget_key_copies EXIT
  (umask 077; printf '%s' "$FLAG_KEY" > Packs/flag-key)
fi
unset FLAG_KEY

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
