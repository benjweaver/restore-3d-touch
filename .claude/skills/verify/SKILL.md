---
name: verify
description: Run the host tests, build and validate the Native 3D Touch package, and list the checks that need pressure-capable hardware. Use before committing a code change, and when asked to verify a change to this project.
---

# Verify Native 3D Touch

This is a Theos tweak with two small Xcode projects beside it. "Verified" means the
host tests pass, the rootless package builds with no warnings and passes validation,
and behavior has been felt on a jailbroken device with 3D Touch hardware.

## Build and test

Needs Xcode, XcodeGen, Theos, `ldid`, `dpkg`, `xz`, and `shellcheck`. The Makefile
looks for Theos in `.theos/` inside the repository; if it is elsewhere, set `THEOS`
first (for example `export THEOS="$HOME/theos"`). Run from the repository root, one
build at a time.

1. `./scripts/test-core.sh`
   Proves the interaction policy and device and OS eligibility in plain C, optimized
   and sanitized. If it says sanitizers are unavailable, report that.
2. `./scripts/build-diagnostic.sh`
   Proves the pressure diagnostic app compiles for iOS, unsigned.
3. `./scripts/build-packages.sh --rootless-only`
   Proves the tweak and preference bundle compile for arm64 and arm64e with `-Werror`.
   Also read the output for linker warnings, which `-Werror` does not catch.
4. `./scripts/test-release.sh --scheme rootless "packages/rootless/dev.benjweaver.native3dtouch_$(awk '/^Version:/{print $2}' control)_iphoneos-arm64.deb"`
   Proves package contents, architectures, and minimum iOS, runs deploy and rollback
   against a stand-in device, and runs `shellcheck`, `plutil`, and `git diff --check`.
5. If `Screenshots/` changed:
   `xcodegen generate --quiet --spec Screenshots/project.yml --project Screenshots && xcodebuild -quiet -project Screenshots/DepictionScreenshots.xcodeproj -scheme DepictionScreenshots -destination 'generic/platform=iOS' -derivedDataPath build/ScreenshotsCheck CODE_SIGNING_ALLOWED=NO build-for-testing`
   Proves the screenshot UI test compiles. Running it needs a paired device.

The rootful build needs Xcode 11.7 and legacy hardware. Say it was not built unless it
was, and don't break its sources.

## Checks that need a real run

Host tests and Simulators cannot produce digitizer pressure. Use only a jailbroken test
device the owner has approved for this package, never a personal daily device, and ask
before installing. Read `docs/deployment.md` for rollback first, then repeat the
relevant items in `docs/testing.md`: light against firm presses at each sensitivity,
Peek and Pop, quick actions, keyboard trackpad, Control Center, disabling restoring
stock behavior, and SpringBoard staying up with no new crash report. Check the settings
pages with VoiceOver and larger text, in light and dark, with contrast of at least 4.5:1.

Don't run the deploy scripts without that approval, or `scripts/publish-apt.sh` to
verify a change.

## Report

Say which commands ran and whether each passed, whether there were warnings, which
device and iOS build any live check used, and what was not run. Record each result as
physical, static, or automated, as `docs/testing.md` does.
