# Native 3D Touch restoration

This rootless jailbreak tweak reconnects real `UITouch.force` input to Apple’s retained force interaction drivers on supported interfaces. The primary target is an iPhone XS Max (`iPhone11,6`, arm64e) running iOS 18.7 build `22H20`. The build guard leaves other devices and builds on stock behavior.

The alpha47 release candidate enables its supported features by default, disables Haptic Touch fallback, and injects into UIKit, SpringBoard, Safari, InputUI, and the diagnostic app. You can disable individual features in Settings → Native 3D Touch. Preferences refresh live; relaunch an affected app or SpringBoard if a particular interaction has cached its driver. The custom iOS 12 Home Screen animation experiment was removed because it reduced performance. Home Screen menus use Apple’s native presentation.

## Current findings

- UIKit delivers changing physical-pressure values through `UITouch.force` on the primary device. The diagnostic observed a maximum possible force of 6.667 and about 90–96 samples per second. These are UIKit values, not raw HID measurements.
- UIKitCore retains `_UIForceClickInteractionDriver` and `UITouchForceGestureRecognizer`; the tweak uses those implementations where its guarded hooks apply.
- The diagnostic’s legacy preview probe reached UIKit’s classic Peek and Pop implementation. On-device testing showed a pressure-responsive preview and commit. This confirms the probe path, not universal legacy Peek and Pop support in every application.
- Home Screen quick actions opened on a firm press in a physical test, and a long light hold did not in that test. Other icon types and gesture conflicts still need broader testing.
- No touch duration or contact-area estimate is used as pressure. The optional Haptic Touch fallback is off by default.

See [research](RESEARCH.md), [architecture](ARCHITECTURE.md), [compatibility](COMPATIBILITY.md), and [physical testing status](TESTING.md) for evidence and limits.

## Build

Requires Xcode, XcodeGen, Theos, and `ldid` on macOS. Theos may be installed in the ignored `.theos` directory or supplied through `THEOS`.

```sh
./scripts/build-diagnostic.sh
make package FINALPACKAGE=1
./scripts/test-core.sh
./scripts/test-release.sh packages/package.deb
```

The diagnostic app is written under `build/PressureDiagnostic/Build/Products/Release-iphoneos/`; the rootless Sileo-compatible package is written under `packages/`. See [deployment and recovery](DEPLOYMENT.md). Do not put device credentials in the repository.

## License and attribution

The source license is pending the project owner’s decision. No third-party tweak source is incorporated. Historical projects and their reuse restrictions are recorded in [RESEARCH_HISTORICAL.md](RESEARCH_HISTORICAL.md).
