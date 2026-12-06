#!/bin/sh
# Screenshots Native 3D Touch on a device for its package depictions: the
# settings, Features, and Test 3D Touch pages, a Pop, and frames of a Peek.
# A UI test (Screenshots/) drives Settings and presses the test image with
# XCTest's pressure press; the Mac captures the device's screen with devicectl
# while the Peek is held. Pick a Peek frame by eye.
#
#   DEVICE_ID=<UDID> DEVELOPMENT_TEAM=<team ID> ./scripts/capture-screenshots.sh
#
# The device must be paired with this Mac, unlocked, in Developer Mode, and
# have the tweak installed. Xcode signs the test with automatic signing, which
# registers its bundle IDs under the team. The test's apps are uninstalled
# afterward. Screenshots go to build/screenshots/<date-time>/, or OUTPUT_DIR.
set -eu

: "${DEVICE_ID:?Set DEVICE_ID to the device UDID (xcrun devicectl list devices)}"
: "${DEVELOPMENT_TEAM:?Set DEVELOPMENT_TEAM to the team ID that signs the UI test}"
project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

out=${OUTPUT_DIR:-"$project_root/build/screenshots/$(date +%Y%m%d-%H%M%S)"}
work="$project_root/build/DepictionScreenshots"
mkdir -p "$out/peek" "$work"
rm -rf "$work/run.xcresult" "$work/capturing" "$work/status" "$work/Build/Products"

xcodegen generate --quiet --spec Screenshots/project.yml --project Screenshots
xcodebuild -quiet \
    -project Screenshots/DepictionScreenshots.xcodeproj \
    -scheme DepictionScreenshots \
    -destination "id=$DEVICE_ID" \
    -derivedDataPath "$work" \
    -allowProvisioningUpdates \
    DEVELOPMENT_TEAM="$DEVELOPMENT_TEAM" \
    build-for-testing

uninstall_test_apps() {
    for app in dev.benjweaver.native3dtouch.screenshots.Host \
        dev.benjweaver.native3dtouch.screenshots.UITests.xctrunner; do
        xcrun devicectl device uninstall app --device "$DEVICE_ID" "$app" \
            >/dev/null 2>&1 || true
    done
}
trap uninstall_test_apps EXIT

# Screenshots the device from the Mac until the test logs the end of the hold.
capture() {
    frame=0
    while [ -f "$work/capturing" ]; do
        frame=$((frame + 1))
        xcrun devicectl device capture screenshot --device "$DEVICE_ID" \
            --destination "$out/peek/frame-$(printf %03d "$frame").png" \
            --quiet >/dev/null 2>&1 || true
    done
}

set -- "$work"/Build/Products/*.xctestrun
{
    status=0
    xcodebuild test-without-building \
        -xctestrun "$1" \
        -destination "id=$DEVICE_ID" \
        -resultBundlePath "$work/run.xcresult" 2>&1 || status=$?
    echo "$status" > "$work/status"
} | while IFS= read -r line; do
    case $line in
        *"SCREENSHOTS: capture start"*)
            touch "$work/capturing"
            capture &
            ;;
        *"SCREENSHOTS: capture end"*)
            rm -f "$work/capturing"
            wait
            ;;
        *"error:"* | *"Test Case"*)
            echo "$line"
            ;;
    esac
done
rm -f "$work/capturing"

if [ "$(cat "$work/status" 2>/dev/null || echo 1)" -ne 0 ]; then
    echo "The UI test failed; see $work/run.xcresult" >&2
    exit 1
fi

# Name each screenshot the test attached by the name it gave it.
xcrun xcresulttool export attachments --path "$work/run.xcresult" \
    --output-path "$work/attachments" >/dev/null
/usr/bin/python3 -I - "$work/attachments" "$out" <<'PYTHON'
import json, shutil, sys
from pathlib import Path

source, destination = Path(sys.argv[1]), Path(sys.argv[2])
for test in json.loads((source / "manifest.json").read_text()):
    for attachment in test.get("attachments", []):
        name = attachment["suggestedHumanReadableName"].split("_")[0]
        shutil.copy(source / attachment["exportedFileName"], destination / f"{name}.png")
PYTHON
rm -rf "$work/attachments"

echo "Screenshots in $out"
ls "$out"
