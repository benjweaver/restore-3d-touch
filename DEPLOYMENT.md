# Local package deployment

The primary device is an iPhone XS Max `iPhone11,6` (D331pAP), arm64e, running iOS 18.7 build 22H20. USB and SSH confirmed Dopamine's rootless `/var/jb` bootstrap, ElleKit 1.2 injection, Sileo 2.5.1, and PreferenceLoader 2.3.3. The package is `iphoneos-arm64` and depends on the injector's `mobilesubstrate` virtual package.

The alpha6 package filters UIKit processes, SpringBoard, and the pressure diagnostic app. Its global, Home Screen, diagnostic, and UIKit menu switches default off. UIKit menus are initially limited to Safari when enabled. No process is automatically restarted by installation.

## Build

Install Theos in a local ignored `.theos` directory with its submodules, or set `THEOS` to an existing installation. Xcode and `ldid` are required. The source tree includes a minimal link stub for the one private Preferences class it uses; it includes no Apple framework binary.

```sh
make clean FINALPACKAGE=1
make package FINALPACKAGE=1
```

The release `.deb` is written to `packages/`. To install over SSH after verifying the device host key:

```sh
DEVICE_HOST=your-device-address ./scripts/deploy-package.sh packages/org.restore3dtouch.native_0.1.0~alpha6_iphoneos-arm64.deb
```

The same `.deb` can be opened in Sileo for local installation. Publishing a repository, choosing the source license, and making a release require the project owner's decision.

To update the standalone diagnostic app without replacing the last copy, build it and run:

```sh
./scripts/build-diagnostic.sh
DEVICE_HOST=your-device-address ./scripts/deploy-diagnostic.sh
```

The diagnostic app is separate from the `.deb`. Its current manual install can read touch force, but iOS denies its sandboxed Documents write; it logs aggregate records locally for controlled tests.

## Recovery

SSH remains separate from SpringBoard injection on the test device. If an enabled experiment destabilizes SpringBoard, run:

```sh
DEVICE_HOST=your-device-address ./scripts/rollback.sh
```

This first disables the package's ElleKit filter, removes the package, and restarts SpringBoard. Dopamine's own [system hook](https://github.com/opa334/Dopamine/blob/3.x/BaseBin/systemhook/src/main.c) also honors `/var/jb/basebin/.safe_mode` to disable tweak injection globally; use Dopamine's tweak-injection setting if SSH recovery is unavailable. Do not modify iOS system binaries.

To inspect recent crash report paths without reading unrelated files:

```sh
DEVICE_HOST=your-device-address ./scripts/list-crashes.sh
```

Alpha6 rereads preferences when an app returns to the foreground after visiting Settings, then refreshes already attached context-menu interactions if the effective enable or fallback setting changed. It saves and restores an application-provided driver override only while it still owns the current override. This path is built and installed but still needs physical-device validation. Relaunch an affected app if a setting does not take effect; restart SpringBoard only if necessary for its Home Screen feature.
