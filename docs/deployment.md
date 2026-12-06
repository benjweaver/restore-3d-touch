# Local package deployment

The research device is an iPhone XS Max `iPhone11,6` (D331pAP), arm64e, on iOS 18.7 build `22H20`. It uses Dopamine rootless with ElleKit 1.2, Sileo 2.5.1, and PreferenceLoader 2.3.3. This is the only physically tested environment.

The injection filter names UIKit, SpringBoard, Safari, InputUI, and the diagnostic app. Hardware/OS eligibility and per-feature class/selector checks keep unsupported paths stock. Main feature switches default on; Haptic Touch fallback and diagnostic logging default off.

## Build and validate

Install Theos with its submodules in the ignored `.theos` directory or set `THEOS` to an existing installation. Current Xcode builds the rootless release artifact. Xcode 11.7 is needed only by contributors building the experimental rootful target with the legacy arm64e ABI.

```sh
./scripts/test-core.sh
./scripts/build-diagnostic.sh
./scripts/build-packages.sh --rootless-only
LEGACY_DEVELOPER_DIR=/Applications/Xcode-11.7.app/Contents/Developer \
  ./scripts/build-packages.sh
```

The release build writes the rootless artifact under `packages/rootless/`. A contributor with Xcode 11.7 can run the full build to also write an experimental rootful artifact under `packages/rootful/`. Validate each artifact that was actually built:

```sh
./scripts/test-release.sh --scheme rootless packages/rootless/dev.benjweaver.native3dtouch_0.1.5_iphoneos-arm64.deb
./scripts/test-release.sh --scheme rootful \
  packages/rootful/dev.benjweaver.native3dtouch_0.1.5_iphoneos-arm.deb
```

To install over SSH, first verify the host key and keep it in `build/device_known_hosts`. Set the device address and run:

```sh
DEVICE_HOST=your-device-address ./scripts/deploy-package.sh \
  packages/rootless/dev.benjweaver.native3dtouch_0.1.5_iphoneos-arm64.deb
```

The device keeps one rollback package, `last-known-good.deb`. A deployment never
promotes the build it replaces, because that build may not have been verified. On
the first scripted deployment, supply a verified package explicitly:

```sh
DEVICE_HOST=your-device-address ROLLBACK_PACKAGE=packages/rootless/known-good.deb \
  ./scripts/deploy-package.sh packages/rootless/dev.benjweaver.native3dtouch_0.1.5_iphoneos-arm64.deb
```

After checking the installed build on the device, make it the rollback target:

```sh
DEVICE_HOST=your-device-address ./scripts/mark-known-good.sh
```

The script refuses if the installed version differs from the last package
`deploy-package.sh` installed.

The SSH workflow intentionally targets the verified rootless research device. Rootful packages use `/Library` paths and should be installed through their target jailbreak’s package manager until a matching recovery workflow is physically tested. Both variants share one package identifier; compatible package managers select the matching architecture.

To install the separate diagnostic app:

```sh
./scripts/build-diagnostic.sh
DEVICE_HOST=your-device-address ./scripts/deploy-diagnostic.sh
```

The script stages through `/var/jb/tmp`, keeps only the active app under
`/var/jb/Applications`, and retains one rollback at
`/var/mobile/Library/Restore3DTouch/diagnostic/previous.app`. This layout is
required because Dopamine rejects a jailbreak environment containing multiple
apps with the same bundle identifier. For a USB port-forward whose verified SSH
key is stored under the phone's network address, set `DEVICE_HOST_KEY_ALIAS` to
that address.

Do not install the same diagnostic build through Xcode while the rootless copy is
present. Xcode installs it under `/var/containers/Bundle/Application`; Dopamine
then sees two apps with `dev.benjweaver.native3dtouch.diagnostic` and refuses to
continue. Remove one installation before changing deployment methods. The
release package does not contain the diagnostic app.

## Recovery and uninstall

The rollback script can disable injection, restore the last package marked known-good, or uninstall:

```sh
DEVICE_HOST=your-device-address ./scripts/rollback.sh disable
DEVICE_HOST=your-device-address ./scripts/rollback.sh reinstall
DEVICE_HOST=your-device-address ./scripts/rollback.sh uninstall
```

`disable` renames the tweak’s ElleKit filter before restarting SpringBoard. `reinstall` restores the saved package and filter. `uninstall` disables injection before package removal and then restarts SpringBoard. Dopamine’s tweak-injection safe mode is an independent recovery route if SSH is unavailable. The tweak does not modify system binaries.

To inspect recent crash report paths:

```sh
DEVICE_HOST=your-device-address ./scripts/list-crashes.sh
```

For matched USB performance captures, run the same interactions once with
injection disabled and once enabled. Keep the duration and interaction sequence
identical:

```sh
DEVICE_UDID=physical-device-udid PROFILE_DURATION=30s ./scripts/profile-device.sh disabled
DEVICE_UDID=physical-device-udid PROFILE_DURATION=30s ./scripts/profile-device.sh enabled
```

The resulting Time Profiler traces stay under `build/profiles/`; the repository
does not upload them.

## Release boundary

The source is GPL-3.0-or-later. Versioned rootless packages are attached to tagged GitHub releases and published to the package repository at `apt.benjweaver.dev` with `scripts/publish-apt.sh vX.Y.Z`, which adds the release's `.deb`, exactly as attached, and the changelog to [benjweaver/apt](https://github.com/benjweaver/apt). A successful build establishes package structure, not physical compatibility; see [testing](testing.md).
