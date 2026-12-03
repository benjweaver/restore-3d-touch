#!/bin/sh
set -eu

: "${DEVICE_HOST:?Set DEVICE_HOST to the device SSH address}"
project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
known_hosts=${SSH_KNOWN_HOSTS:-"$project_root/build/device_known_hosts"}
device_user=${DEVICE_USER:-root}
device_port=${DEVICE_PORT:-22}
app="$project_root/build/PressureDiagnostic/Build/Products/Release-iphoneos/PressureDiagnostic.app"
stage="/var/jb/Applications/PressureDiagnostic.staged.$(date +%s).app"

if [ ! -f "$known_hosts" ] || [ ! -f "$app/PressureDiagnostic" ]; then
    echo "Verified SSH known-hosts file or built app missing" >&2
    exit 2
fi

ldid -S "$app/PressureDiagnostic"
scp -r -P "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="$known_hosts" "$app" \
    "$device_user@$DEVICE_HOST:$stage"

ssh -p "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="$known_hosts" "$device_user@$DEVICE_HOST" \
    "/var/jb/usr/bin/sh -s '$stage'" <<'REMOTE'
set -eu
stage=$1
current=/var/jb/Applications/PressureDiagnostic.app
backup="/var/jb/Applications/PressureDiagnostic.backup.$(date +%s)"
/var/jb/usr/bin/killall PressureDiagnostic >/dev/null 2>&1 || true
mv "$current" "$backup"
restore() {
    if [ -d "$backup" ]; then
        if [ -e "$current" ]; then
            mv "$current" "/var/jb/Applications/PressureDiagnostic.failed.$(date +%s)"
        fi
        mv "$backup" "$current"
        /var/jb/usr/bin/uicache -p "$current"
    fi
}
trap restore EXIT
mv "$stage" "$current"
/var/jb/usr/bin/uicache -p "$current"
trap - EXIT
/var/jb/usr/bin/uiopen --bundleid org.restore3dtouch.pressurediagnostic
echo "Previous diagnostic app: $backup"
REMOTE
