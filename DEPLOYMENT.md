# Local package deployment

The research device is an iPhone XS Max `iPhone11,6` (D331pAP), arm64e, on iOS 18.7 build `22H20`. It uses Dopamine rootless with ElleKit 1.2, Sileo 2.5.1, and PreferenceLoader 2.3.3. The current package targets `iphoneos-arm64` and depends on the jailbreak injector’s `mobilesubstrate` virtual package.

The current injection filter names UIKit, SpringBoard, Safari, InputUI, and the diagnostic app. The tweak’s exact model/build guard keeps unsupported targets on stock behavior. Main feature switches currently default on, Haptic Touch fallback and diagnostic logging default off. The Settings bundle sends a live preference notification; an interaction with cached state may require an app relaunch.

## Build and validate

Install Theos with its submodules in the ignored `.theos` directory or set `THEOS` to an existing installation. Xcode and `ldid` are required.

```sh
./scripts/test-core.sh
./scripts/build-diagnostic.sh
make clean FINALPACKAGE=1
make package FINALPACKAGE=1
```

The rootless `.deb` is written under `packages/`. Validate a package before installation:

```sh
./scripts/validate-package.sh packages/package.deb
./scripts/test-release.sh packages/package.deb
```

To install over SSH, first verify the host key and keep it in `build/device_known_hosts`. Set the device address and run:

```sh
DEVICE_HOST=your-device-address ./scripts/deploy-package.sh packages/package.deb
```

On the first deployment from an older manually installed build, supply that known-good package explicitly:

```sh
DEVICE_HOST=your-device-address ROLLBACK_PACKAGE=packages/known-good.deb \
  ./scripts/deploy-package.sh packages/package.deb
```

The script validates candidate and rollback identity, architecture, version, and hash before installation. It retains the previously deployed package on later runs and refuses a first scripted upgrade without a recovery package. It does not store credentials. The same package can be installed locally through Sileo.

To install the separate diagnostic app:

```sh
./scripts/build-diagnostic.sh
DEVICE_HOST=your-device-address ./scripts/deploy-diagnostic.sh
```

## Recovery and uninstall

The rollback script can disable injection, restore the last-known-good package, or uninstall:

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

The source license, public repository hosting, and any package repository or public release remain decisions for the project owner. A successful build or install does not establish compatibility beyond the primary device/build; see [TESTING.md](TESTING.md).
