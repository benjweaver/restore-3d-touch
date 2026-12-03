#!/bin/sh
set -eu

: "${DEVICE_UDID:?Set DEVICE_UDID to the physical test device UDID}"
profile_label=${1:-enabled}
profile_duration=${PROFILE_DURATION:-30s}
case "$profile_label" in
    *[!A-Za-z0-9._-]*)
        echo "Profile label may contain only letters, numbers, dot, underscore, and hyphen" >&2
        exit 2
        ;;
esac
case "$profile_duration" in
    *[!0-9smh]*)
        echo "PROFILE_DURATION must be an xctrace duration such as 30s or 2m" >&2
        exit 2
        ;;
esac

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
output_directory="$project_root/build/profiles"
mkdir -p "$output_directory"
timestamp=$(date -u +%Y%m%dT%H%M%SZ)
output="$output_directory/$timestamp-$profile_label.trace"

echo "Recording $profile_label for $profile_duration. Exercise the same interactions used in the comparison run."
xcrun xctrace record \
    --template 'Time Profiler' \
    --device "$DEVICE_UDID" \
    --all-processes \
    --time-limit "$profile_duration" \
    --output "$output"
echo "Saved profile: $output"
