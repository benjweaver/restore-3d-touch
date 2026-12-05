#!/bin/sh
set -eu

package_scheme=rootless
if [ "${1:-}" = --scheme ]; then
    package_scheme=$2
    shift 2
fi
if [ "$#" -ne 1 ]; then
    echo "Usage: $0 [--scheme rootless|rootful] package.deb" >&2
    exit 2
fi
case "$package_scheme" in rootless|rootful) ;; *) echo "Unknown scheme: $package_scheme" >&2; exit 2 ;; esac

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

./scripts/test-core.sh
./scripts/validate-package.sh --scheme "$package_scheme" "$1"
if [ "$package_scheme" = rootless ]; then
    ./Tests/DeploymentScriptsTests.sh "$1"
fi
shellcheck scripts/*.sh Tests/DeploymentScriptsTests.sh Tests/fixtures/mock-transport.sh
plutil -lint \
    Tweak/Restore3DTouch.plist \
    Preferences/Resources/Info.plist \
    Preferences/Resources/Root.plist \
    Preferences/Resources/Features.plist \
    Preferences/Resources/Advanced.plist \
    layout/Library/PreferenceLoader/Preferences/Restore3DTouch.plist
git diff --check

echo "Release tests passed"
