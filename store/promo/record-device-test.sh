#!/bin/bash
# Records the reels of a promo video on the iPhone (store/promo/README.md).
#
#   store/promo/record-device-test.sh issue-1            # builds and shows the plan
#   store/promo/record-device-test.sh issue-1 --go       # and records, with posters and without
#   TAKES="posters-1 store" store/promo/record-device-test.sh issue-1 --go
#
# TEXT: the size of the app's text in the takes, one of the iPhone's own (L is
# the usual one). XL by default: from XXL on, the app breaks the buttons into two
# rows.
#
# BROWSE=1 also scrolls the list, and the page of the film it opens.
#
# LOOK=light records in light mode, BACKDROPS=0 without the films' stills.
#
# The «bookmarks» take saves reviews and finds them again in People. SAVES says
# what to do on each reel after the first (1 saves it, 0 passes it by), REOPEN
# which film to open at the end:
#   TAKES=bookmarks SAVES=1101 REOPEN=Whalefall store/promo/record-device-test.sh issue-2 --go
#
# The «store» take opens the app's page in the iPhone's App Store and takes its
# picture. It taps nothing there.
#
# Installs «ville. pruebas» (agu.VILLE.pruebas), an app apart: the VILLE on the
# iPhone, its library and its Settings aren't touched. Never the simulator.
# Needs: the iPhone connected and unlocked, Developer Mode and Enable UI
# Automation on. Its ID is never written to a file.
#
# The name has "device-test" in it so the other apps' robots see this one in the
# shared turn (~/Library/Caches/device-test.turn).

set -euo pipefail
cd "$(dirname "$0")/../.."

stop() { echo "record: $*" >&2; exit 1; }

name="${1:-}"
[ -n "$name" ] || stop "which video? For example: issue-1"
go=false
[ "${2:-}" = "--go" ] && go=true
here="store/promo"
reviews="$here/$name.json"
[ -f "$reviews" ] || stop "$reviews is missing: $here/reviews.py $here/$name.txt > $reviews"
count="$(python3 -I -c 'import json,sys; print(len(json.load(open(sys.argv[1]))))' "$reviews")"

turn="$HOME/Library/Caches/device-test.turn"
work="$here/out/$name"
build="$here/out/build"
mkdir -p "$work"

# Gives the turn back, only if it's ours, and keeps the exit code.
leave() {
  local code=$?
  $finished || [ "$code" -ne 0 ] || code=1   # bash 3.2 says 0 when it stops on an unset variable
  if [ "$(readlink "$turn" 2>/dev/null || true)" = "${mine:-none}" ]; then rm -f "$turn"; fi
  exit "$code"
}
finished=false
trap leave EXIT
if $go; then
  mine="$$ «ville. promo», since $(date +%H:%M)"
  ln -sn "$mine" "$turn" 2>/dev/null || stop "another robot has the iPhone ($(readlink "$turn")): wait for it"
  pgrep -f "xcodebuild test" >/dev/null && stop "another robot is running: wait for it"
fi

# The Debug build of the app, with another ID and name. -destination generic:
# building needs no iPhone.
echo "Building…"
xcodebuild build-for-testing \
  -project VILLE/VILLE.xcodeproj -scheme VILLE -configuration Debug \
  -destination "generic/platform=iOS" -derivedDataPath "$build" \
  VILLE_ID_SUFFIX=.pruebas VILLE_DISPLAY_NAME="ville. pruebas" \
  > "$work/build.log" 2>&1 || { grep -E "error:" "$work/build.log" | head; stop "didn't build: $work/build.log"; }

app="$(ls -d "$build"/Build/Products/Debug-iphoneos/VILLE.app)"
id="$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$app/Info.plist")"
[ "$id" = "agu.VILLE.pruebas" ] || stop "the build is $id and not the test app: NOT installing it"
echo "Built: $id, «$(/usr/libexec/PlistBuddy -c 'Print CFBundleDisplayName' "$app/Info.plist")», $count reviews"
if ! $go; then
  echo "Dry run. --go installs it on the iPhone and records $count reels and the store page."
  finished=true
  exit 0
fi

list="$(mktemp)"
xcrun devicectl list devices --json-output "$list" >/dev/null
udid="$(python3 -I - "$list" <<'PY'
import json, sys
phones = [d["hardwareProperties"] for d in json.load(open(sys.argv[1]))["result"]["devices"]]
phones = [p for p in phones if p.get("platform") == "iOS" and p.get("deviceType") == "iPhone" and p.get("reality") == "physical"]
if not phones:
    sys.exit("record: no physical iPhone paired with this Mac")
print(phones[0]["udid"])
PY
)"
rm -f "$list"

for each in ${TAKES:-posters-1 posters-0 store}; do
  take="$work/$each"
  posters="${each#posters-}" test="testReels"
  if [ "$each" = store ]; then test="testStorePage"; fi
  if [ "$each" = bookmarks ]; then test="testBookmarks" posters=1; fi
  rm -rf "$take" "$take.xcresult"
  mkdir -p "$take"
  # Xcode only keeps the recording of what fails, unless the run says so.
  run="$build/Build/Products/promo.xctestrun"
  python3 -I - "$build/Build/Products" "$run" "$reviews" "$count" "$posters" <<'PY'
import glob, json, os, plistlib, sys
products, target, reviews, count, posters = sys.argv[1:]
source = [f for f in glob.glob(f"{products}/*.xctestrun") if f != target]
if len(source) != 1:
    sys.exit(f"record: expected one .xctestrun, found {len(source)}")
plan = plistlib.load(open(source[0], "rb"))
targets = [t for c in plan["TestConfigurations"] for t in c["TestTargets"]] if "TestConfigurations" in plan else [v for k, v in plan.items() if not k.startswith("__")]
for t in targets:
    t["SystemAttachmentLifetime"] = "keepAlways"
    t["PreferredScreenCaptureFormat"] = "screenRecording"
    t.setdefault("EnvironmentVariables", {}).update(
        PROMO_REVIEWS=json.dumps(json.load(open(reviews)), ensure_ascii=False), PROMO_COUNT=count, PROMO_POSTERS=posters, PROMO_TEXT=os.environ.get("TEXT", "XL"),
        PROMO_APPEARANCE=os.environ.get("LOOK", "dark"), PROMO_BACKDROPS=os.environ.get("BACKDROPS", "1"),
        PROMO_SAVES=os.environ.get("SAVES", "1101"), PROMO_REOPEN=os.environ.get("REOPEN", ""), PROMO_BROWSE=os.environ.get("BROWSE", "0"),
        PROMO_STORE="https://apps.apple.com/app/id6829207754")
plistlib.dump(plan, open(target, "wb"))
PY
  echo "Recording ${each}…"
  xcodebuild test-without-building -xctestrun "$run" -destination "platform=iOS,id=$udid" \
    -only-testing:"VILLEStoreShots/PromoReels/$test" -resultBundlePath "$take.xcresult" \
    > "$take/run.log" 2>&1 || { grep -E "error:|failed" "$take/run.log" | head -5; stop "the take failed: $take/run.log"; }
  xcrun xcresulttool export attachments --path "$take.xcresult" --output-path "$take" >/dev/null
  ls "$take" | grep -cE "mp4|png" || true
done
finished=true
echo "Done: $work"
