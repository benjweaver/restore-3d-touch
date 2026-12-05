#!/bin/sh
set -eu

# Stands in for ssh and scp. It logs each call, then runs the remote half
# locally: device paths under /var/jb and /var/mobile are moved under
# MOCK_DEVICE_ROOT, where Tests/DeploymentScriptsTests.sh provides stub device
# tools. Set MOCK_CORRUPT_UPLOAD=1 to alter every uploaded file.

: "${MOCK_TRANSPORT_LOG:?Set MOCK_TRANSPORT_LOG}"
: "${MOCK_DEVICE_ROOT:?Set MOCK_DEVICE_ROOT}"
tool=$(basename "$0")
printf '%s' "$tool" >> "$MOCK_TRANSPORT_LOG"
for argument in "$@"; do
    printf ' <%s>' "$argument" >> "$MOCK_TRANSPORT_LOG"
done
printf '\n' >> "$MOCK_TRANSPORT_LOG"

to_device_paths() {
    sed -e "s|/var/jb|$MOCK_DEVICE_ROOT/var/jb|g" \
        -e "s|/var/mobile|$MOCK_DEVICE_ROOT/var/mobile|g"
}

# Drop options so only operands remain.
operands=
while [ "$#" -gt 0 ]; do
    case "$1" in
        -P|-p|-o) shift 2 ;;
        -r|-q) shift ;;
        *)
            operands="$operands$(printf '%s' "$1" | sed "s/'/'\\\\''/g; s/^/'/; s/\$/' /")"
            shift
            ;;
    esac
done
eval "set -- $operands"

case "$tool" in
    scp)
        destination=$(eval "printf '%s' \"\${$#}\"")
        remote_path=$(printf '%s' "${destination#*:}" | to_device_paths)
        mkdir -p "$(dirname "$remote_path")"
        while [ "$#" -gt 1 ]; do
            cp -R "$1" "$remote_path"
            shift
        done
        if [ "${MOCK_CORRUPT_UPLOAD:-0}" = 1 ] && [ -f "$remote_path" ]; then
            printf 'corrupt' >> "$remote_path"
        fi
        ;;
    ssh)
        shift # host
        command=${1:-sh -s}
        script=$(mktemp "${TMPDIR:-/tmp}/mock-remote.XXXXXX")
        to_device_paths > "$script"
        cat "$script" >> "$MOCK_TRANSPORT_LOG"
        status=0
        eval "$(printf '%s' "$command" | to_device_paths)" < "$script" || status=$?
        rm -f "$script"
        exit "$status"
        ;;
esac
