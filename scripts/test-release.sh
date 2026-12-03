#!/bin/sh
set -eu

if [ "$#" -ne 1 ]; then
    echo "Usage: $0 package.deb" >&2
    exit 2
fi

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

./scripts/test-core.sh
./scripts/validate-package.sh "$1"
./Tests/DeploymentScriptsTests.sh "$1"
shellcheck scripts/*.sh Tests/DeploymentScriptsTests.sh Tests/fixtures/mock-transport.sh
plutil -lint \
    Tweak/Restore3DTouch.plist \
    Preferences/Resources/Info.plist \
    Preferences/Resources/Root.plist \
    layout/Library/PreferenceLoader/Preferences/Restore3DTouch.plist
git diff --check

echo "Release tests passed"
