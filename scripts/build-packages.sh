#!/bin/sh
set -eu

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

rootless_only=false
if [ "${1:-}" = --rootless-only ]; then
    rootless_only=true
    shift
fi
if [ "$#" -ne 0 ]; then
    echo "Usage: $0 [--rootless-only]" >&2
    exit 2
fi
if [ "$rootless_only" = false ]; then
    : "${LEGACY_DEVELOPER_DIR:?Set LEGACY_DEVELOPER_DIR to Xcode 11.7 for the iOS 13 arm64e ABI}"
    legacy_version=$(DEVELOPER_DIR="$LEGACY_DEVELOPER_DIR" xcodebuild -version | sed -n '1s/^Xcode //p')
    case "$legacy_version" in
        11.7*) ;;
        *) echo "Rootful iOS 13 builds require Xcode 11.7, not Xcode $legacy_version" >&2; exit 2 ;;
    esac
fi

make THEOS_PACKAGE_SCHEME=rootless clean FINALPACKAGE=1
make THEOS_PACKAGE_SCHEME=rootless THEOS_PACKAGE_ARCH=iphoneos-arm64 \
    THEOS_PACKAGE_DIR=packages/rootless package FINALPACKAGE=1

if [ "$rootless_only" = false ]; then
    DEVELOPER_DIR="$LEGACY_DEVELOPER_DIR" make THEOS_PACKAGE_SCHEME= clean FINALPACKAGE=1
    DEVELOPER_DIR="$LEGACY_DEVELOPER_DIR" make THEOS_PACKAGE_SCHEME= \
        THEOS_PACKAGE_ARCH=iphoneos-arm THEOS_PACKAGE_DIR=packages/rootful \
        _THEOS_DEB_PACKAGE_CONTROL_PATH="$project_root/control.rootful" \
        package FINALPACKAGE=1
fi

if [ "$rootless_only" = true ]; then
    echo "Built rootless package under packages/rootless/."
else
    echo "Built rootless and rootful packages under packages/."
fi
