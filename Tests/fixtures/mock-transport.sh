#!/bin/sh
set -eu

: "${MOCK_TRANSPORT_LOG:?Set MOCK_TRANSPORT_LOG}"
printf '%s' "$(basename "$0")" >> "$MOCK_TRANSPORT_LOG"
for argument in "$@"; do
    printf ' <%s>' "$argument" >> "$MOCK_TRANSPORT_LOG"
done
printf '\n' >> "$MOCK_TRANSPORT_LOG"

if [ "$(basename "$0")" = ssh ]; then
    cat >> "$MOCK_TRANSPORT_LOG"
fi
