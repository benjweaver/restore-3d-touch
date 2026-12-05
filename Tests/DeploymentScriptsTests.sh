#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 package.deb" >&2
    exit 2
fi

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
package=$1
expected_version=$("$project_root/scripts/package-field.sh" "$package" Version)
"$project_root/scripts/validate-package-version.sh" '1:0.1.0-1'
if "$project_root/scripts/validate-package-version.sh" "0.1'; touch /tmp/unsafe; #"; then
    echo "Unsafe package version was accepted" >&2
    exit 1
fi
temporary_directory=$(mktemp -d "${TMPDIR:-/tmp}/restore3dtouch-deploy-tests.XXXXXX")
trap 'rm -rf "$temporary_directory"' EXIT HUP INT TERM

mock_bin="$temporary_directory/bin"
mkdir "$mock_bin"
ln -s "$project_root/Tests/fixtures/mock-transport.sh" "$mock_bin/ssh"
ln -s "$project_root/Tests/fixtures/mock-transport.sh" "$mock_bin/scp"
known_hosts="$temporary_directory/known_hosts"
transport_log="$temporary_directory/transport.log"
: > "$known_hosts"
: > "$transport_log"

export MOCK_TRANSPORT_LOG="$transport_log"
export DEVICE_HOST=192.0.2.1
export SSH_KNOWN_HOSTS="$known_hosts"
ROLLBACK_PACKAGE="$package" PATH="$mock_bin:$PATH" \
    "$project_root/scripts/deploy-package.sh" "$package"

package_hash=$(shasum -a 256 "$package" | awk '{print $1}')
package_hash_prefix=$(printf '%.16s' "$package_hash")
grep -F '<StrictHostKeyChecking=yes>' "$transport_log" >/dev/null
grep -F '<HostKeyAlias=192.0.2.1>' "$transport_log" >/dev/null
grep -F "/var/jb/tmp/restore3dtouch-$package_hash_prefix.deb" "$transport_log" >/dev/null
grep -F "/var/jb/tmp/restore3dtouch-rollback-$package_hash_prefix.deb" "$transport_log" >/dev/null
grep -F "$expected_version" "$transport_log" >/dev/null
grep -F "test \"\$(/var/jb/usr/bin/dpkg-deb --field \"\$stage\" Package)\" = org.restore3dtouch.native" \
    "$transport_log" >/dev/null
grep -F 'archive=/var/mobile/Library/Restore3DTouch/packages' "$transport_log" >/dev/null
rollback_precedence_line=$(grep -n -F 'rollback_stage" != none; then' \
    "$project_root/scripts/deploy-package.sh" | head -n 1 | cut -d: -f1)
current_archive_line=$(grep -n -F 'current"; then' \
    "$project_root/scripts/deploy-package.sh" | head -n 1 | cut -d: -f1)
if [ "$rollback_precedence_line" -ge "$current_archive_line" ]; then
    echo "Explicit rollback package does not take precedence over the current archive" >&2
    exit 1
fi
grep -F 'No last-known-good package is available; set ROLLBACK_PACKAGE' \
    "$transport_log" >/dev/null

for action in disable reinstall uninstall; do
    PATH="$mock_bin:$PATH" "$project_root/scripts/rollback.sh" "$action"
    grep -F "'$action'" "$transport_log" >/dev/null
done

PATH="$mock_bin:$PATH" "$project_root/scripts/verify-device-state.sh"
grep -F 'dpkg-query' "$transport_log" >/dev/null
grep -F 'directory=/var/jb/Library/MobileSubstrate/DynamicLibraries' "$transport_log" >/dev/null

diagnostic_script="$project_root/scripts/deploy-diagnostic.sh"
grep -F 'stage="/var/jb/tmp/PressureDiagnostic.staged.' "$diagnostic_script" >/dev/null
grep -F 'data_directory=/var/mobile/Library/Restore3DTouch/diagnostic' \
    "$diagnostic_script" >/dev/null
grep -F "backup=\$data_directory/previous.app" "$diagnostic_script" >/dev/null
grep -F "HostKeyAlias=\"\$host_key_alias\"" "$diagnostic_script" >/dev/null
if grep -E '^stage="/var/jb/Applications|^backup="/var/jb/Applications|mv .*failed.*Applications' \
    "$diagnostic_script" >/dev/null; then
    echo "Diagnostic deployment artifacts must not be stored in Applications" >&2
    exit 1
fi

echo "Deployment script tests passed"
