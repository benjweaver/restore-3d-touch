#!/bin/sh
set -eu

project_root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
cd "$project_root"

xcodegen generate --spec Diagnostic/project.yml --project Diagnostic
xcodebuild -quiet \
    -project Diagnostic/PressureDiagnostic.xcodeproj \
    -scheme PressureDiagnostic \
    -configuration Release \
    -sdk iphoneos \
    -destination 'generic/platform=iOS' \
    -derivedDataPath build/PressureDiagnostic \
    CODE_SIGNING_ALLOWED=NO \
    build
