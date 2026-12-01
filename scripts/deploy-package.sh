#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "Usage: DEVICE_HOST=host $0 package.deb" >&2
    exit 2
fi
: "${DEVICE_HOST:?Set DEVICE_HOST to the device SSH address}"

project_root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
known_hosts=${SSH_KNOWN_HOSTS:-"$project_root/build/device_known_hosts"}
device_user=${DEVICE_USER:-root}
device_port=${DEVICE_PORT:-22}
package=$1

if [ ! -f "$package" ] || [ ! -f "$known_hosts" ]; then
    echo "Package or verified SSH known-hosts file missing" >&2
    exit 2
fi

scp -P "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="$known_hosts" "$package" \
    "$device_user@$DEVICE_HOST:/var/jb/tmp/restore3dtouch-incoming.deb"
ssh -p "$device_port" -o BatchMode=yes -o StrictHostKeyChecking=yes \
    -o UserKnownHostsFile="$known_hosts" "$device_user@$DEVICE_HOST" \
    '/var/jb/usr/bin/dpkg-deb --field /var/jb/tmp/restore3dtouch-incoming.deb Package Architecture Version && /var/jb/usr/bin/dpkg -i /var/jb/tmp/restore3dtouch-incoming.deb'

echo "Installed package. Restart only an affected process after enabling its feature."
