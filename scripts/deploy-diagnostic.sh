#!/bin/sh
set -eu

: "${DEVICE_HOST:?Set DEVICE_HOST to the device SSH address}"
project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
known_hosts=${SSH_KNOWN_HOSTS:-"$project_root/build/device_known_hosts"}
device_user=${DEVICE_USER:-root}
device_port=${DEVICE_PORT:-22}
host_key_alias=${DEVICE_HOST_KEY_ALIAS:-$DEVICE_HOST}
app="$project_root/build/PressureDiagnostic/Build/Products/Release-iphoneos/PressureDiagnostic.app"
stage="/var/jb/tmp/PressureDiagnostic.staged.$(date +%s).app"

if [ ! -f "$known_hosts" ] || [ ! -f "$app/PressureDiagnostic" ]; then
    echo "Verified SSH known-hosts file or built app missing" >&2
    exit 2
fi

ldid -S "$app/PressureDiagnostic"
scp -r -P "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o HostKeyAlias="$host_key_alias" -o UserKnownHostsFile="$known_hosts" "$app" \
    "$device_user@$DEVICE_HOST:$stage"

ssh -p "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o HostKeyAlias="$host_key_alias" -o UserKnownHostsFile="$known_hosts" \
    "$device_user@$DEVICE_HOST" \
    "/var/jb/usr/bin/sh -s '$stage'" <<'REMOTE'
set -eu
stage=$1
current=/var/jb/Applications/PressureDiagnostic.app
data_directory=/var/mobile/Library/Restore3DTouch/diagnostic
backup=$data_directory/previous.app
mkdir -p "$data_directory"

# Dopamine scans /var/jb/Applications recursively for duplicate bundle IDs before
# jailbreaking. Older versions of this script stored staged and rollback copies
# there, which made a safe diagnostic deployment prevent Dopamine from starting.
# Keep exactly one copy in Applications, retain one rollback in the tweak's
# mobile-data directory, and discard obsolete artifacts from older deployments.
for artifact in \
    /var/jb/Applications/PressureDiagnostic.backup.* \
    /var/jb/Applications/PressureDiagnostic.before-recording \
    /var/jb/Applications/PressureDiagnostic.failed.* \
    /var/jb/Applications/PressureDiagnostic.prepackage \
    /var/jb/Applications/PressureDiagnostic.previous \
    /var/jb/Applications/PressureDiagnostic.staged.*
do
    if [ -e "$artifact" ]; then
        rm -rf "$artifact"
    fi
done

/var/jb/usr/bin/killall PressureDiagnostic >/dev/null 2>&1 || true
if [ -e "$backup" ]; then
    rm -rf "$backup"
fi
if [ -e "$current" ]; then
    mv "$current" "$backup"
fi
restore() {
    if [ -e "$current" ]; then
        rm -rf "$current"
    fi
    if [ -d "$backup" ]; then
        mv "$backup" "$current"
        /var/jb/usr/bin/uicache -p "$current"
    fi
}
trap restore EXIT
mv "$stage" "$current"
/var/jb/usr/bin/uicache -p "$current"
trap - EXIT
/var/jb/usr/bin/uiopen --bundleid dev.benjweaver.native3dtouch.diagnostic
echo "Previous diagnostic app: $backup"
REMOTE
