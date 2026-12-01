#!/bin/sh
set -eu

: "${DEVICE_HOST:?Set DEVICE_HOST to the device SSH address}"
project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
known_hosts=${SSH_KNOWN_HOSTS:-"$project_root/build/device_known_hosts"}
device_user=${DEVICE_USER:-root}
device_port=${DEVICE_PORT:-22}

# The filter is moved first. If package removal fails, the renamed file remains
# unrecognized by ElleKit, so a subsequent SpringBoard restart still fails open.
ssh -p "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="$known_hosts" "$device_user@$DEVICE_HOST" \
    'if test -f /var/jb/usr/lib/TweakInject/Restore3DTouch.plist; then mv /var/jb/usr/lib/TweakInject/Restore3DTouch.plist /var/jb/usr/lib/TweakInject/Restore3DTouch.plist.disabled; fi; status=0; /var/jb/usr/bin/dpkg -r org.restore3dtouch.native || status=$?; if test "$status" -eq 0; then rm -f /var/jb/usr/lib/TweakInject/Restore3DTouch.plist.disabled; fi; /var/jb/usr/bin/sbreload; exit "$status"'
