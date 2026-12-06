# Native 3D Touch restoration

This jailbreak tweak reconnects real `UITouch.force` input to Apple’s retained force interaction drivers. The release artifact is rootless for iOS 15–18. The source also contains a rootful iOS 13–18 build path for contributors with Xcode 11.7 and matching test hardware. Runtime eligibility requires an allowlisted pressure-capable model, a supported OS for that model, UIKit’s force capability, and the private classes and selectors needed by each feature. Unsupported devices and unavailable feature paths stay stock.

The only physically tested target remains the iPhone XS Max (`iPhone11,6`, arm64e) on iOS 18.7 build `22H20`, using Dopamine rootless and ElleKit. Other listed combinations are experimental, not verified. Version 0.1.5 enables supported features by default, disables Haptic Touch fallback, and keeps Apple’s native presentation instead of the removed custom Home Screen animation.

Settings uses outcome-based controls: global enable, Light/Medium/Firm sensitivity, optional touch-and-hold fallback, a Test 3D Touch page with a Peek and Pop image and a live pressure meter, feature kill switches, and per-application exclusions. The Excluded Apps page uses [AltList](https://github.com/opa334/AltList), which the package depends on, so the app picker follows AltList as iOS changes.

## Current findings

- UIKit delivers changing physical-pressure values through `UITouch.force` on the primary device. The diagnostic observed a maximum possible force of 6.667 and about 90–96 samples per second. These are UIKit values, not raw HID measurements.
- UIKitCore retains `_UIForceClickInteractionDriver` and `UITouchForceGestureRecognizer`; the tweak uses those implementations where its guarded hooks apply.
- The diagnostic’s legacy preview probe reached UIKit’s classic Peek and Pop implementation. On-device testing showed a pressure-responsive preview and commit. This confirms the probe path, not universal legacy Peek and Pop support in every application.
- Home Screen quick actions opened on a firm press in a physical test, and a long light hold did not in that test. Other icon types and gesture conflicts still need broader testing.
- No touch duration or contact-area estimate is used as pressure. The optional Haptic Touch fallback is off by default.


## Build

Requires Xcode, XcodeGen, Theos, and `ldid` on macOS; `test-release.sh` also needs `shellcheck` and `xz`. Current Xcode builds the supported rootless iOS 15–18 release artifact. The optional rootful contribution path requires Xcode 11.7 because iOS 13 uses Apple’s legacy arm64e ABI on the XS family.

```sh
./scripts/test-core.sh
./scripts/build-diagnostic.sh
./scripts/build-packages.sh --rootless-only
./scripts/test-release.sh --scheme rootless \
  packages/rootless/dev.benjweaver.native3dtouch_0.1.5_iphoneos-arm64.deb
# With Xcode 11.7 installed:
LEGACY_DEVELOPER_DIR=/Applications/Xcode-11.7.app/Contents/Developer \
  ./scripts/build-packages.sh
```

The release build writes the rootless artifact under `packages/rootless/`, named for its version. Contributors can produce an experimental rootful artifact under `packages/rootful/` after supplying Xcode 11.7. See [deployment and recovery](docs/deployment.md). Do not put device credentials in the repository.

## Install

Add the repository at <https://apt.benjweaver.dev/> to Sileo or Zebra and install Native 3D Touch from it, or download the rootless `.deb` from the tagged GitHub release and install it with Sileo. It depends on AltList (`com.opa334.altlist`), which Sileo installs from BigBoss if it is not already present. Apple firmware, framework binaries, and extracted system files are not included.

## Documentation

- [Compatibility](docs/compatibility.md): supported devices and iOS versions, and what has been tested.
- [Testing](docs/testing.md): physical and automated test results.
- [Architecture](docs/architecture.md): how the tweak, Settings bundle, and scripts fit together.
- [Deployment and recovery](docs/deployment.md): building, installing over SSH, rollback, and profiling.
- [Release checklist](docs/release-checklist.md) and [roadmap](docs/roadmap.md).
- [Research](docs/research/README.md): firmware, UIKit, keyboard, and system UI findings behind each hook.

## License and attribution

Native 3D Touch is licensed under [GPL-3.0-or-later](LICENSE). No third-party tweak source is incorporated. Earlier 3D Touch tweaks and their reuse restrictions are recorded in [prior tweaks](docs/research/prior-tweaks.md).
