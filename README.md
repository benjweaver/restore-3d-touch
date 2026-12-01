# Native 3D Touch restoration

This project is restoring genuine hardware-pressure activation of native context menus on the iPhone XS Max running iOS 18.7 (build 22H20). The current experimental rootless package filters UIKit processes, SpringBoard, and the pressure diagnostic app; all force features default off. A force-driven Home Screen quick actions menu and the original continuous Peek and Pop animation have been observed on the physical device. UIKit application coverage, keyboard behavior, and older iOS versions remain under investigation.

## Current evidence

- Apple's 22H20 XS Max multitouch firmware declares force support and a `3DTouch` report group.
- On the physical XS Max, the diagnostic receives changing `UITouch.force` values, reports `maximumPossibleForce` as 6.667, and has shown event rates around 90–96 samples/s. These are UIKit values, not a raw HID trace.
- UIKitCore retains `_UIForceClickInteractionDriver` and `UITouchForceGestureRecognizer`. The diagnostic can select the native force driver, and the installed tweak makes that driver appear in the diagnostic's stock interaction when its switches are enabled. A native menu has appeared with the force driver active. Exact activation latency and false activation rate remain unmeasured.
- With the Home Screen feature enabled and Haptic Touch fallback off, a firm press on the Safari icon opened its [native quick actions menu](docs/evidence/home-force-menu.png); a long light hold did not in that first physical test. Other icons and gesture conflicts remain untested.
- The deprecated preview registration still reaches UIKit's `_UIPreviewInteractionClassicImpl` on iOS 18.7. On the research phone, the physical-force provider stayed active through preview preparation, presentation, and commit. Native Peek presentation occurred near force 3.0 and Pop near 5.5–6.2; the preview expanded continuously with pressure. A low-force callback only prepares the preview. System-wide adoption and controlled false-activation testing remain open.
- No elapsed-time, contact-area, or synthetic-pressure path is used for force activation. The Haptic Touch timer driver is excluded when fallback is off.

See [RESEARCH.md](RESEARCH.md), [ARCHITECTURE.md](ARCHITECTURE.md), [COMPATIBILITY.md](COMPATIBILITY.md), and [TESTING.md](TESTING.md) for evidence and limits.

## Build and install

Requires Xcode, XcodeGen, Theos, and `ldid` on macOS. Theos can be installed in the ignored `.theos` directory or supplied through `THEOS`.

```sh
./scripts/build-diagnostic.sh
make package FINALPACKAGE=1
```

The diagnostic bundle is written under `build/PressureDiagnostic/Build/Products/Release-iphoneos/`; the rootless Sileo compatible `.deb` is written under `packages/`. Device deployment and rollback commands are in [DEPLOYMENT.md](DEPLOYMENT.md). No credentials belong in this repository.

## Test the shared recognition core

```sh
./scripts/test-core.sh
```

The thresholds in the core tests are fixtures only. The installed tweak currently uses Apple's retained force recognizer and its native threshold. Custom sensitivity and calibrated Peek and Pop thresholds are not yet wired into UIKit.

## License and attribution

The source license is pending the project owner's decision. No third-party tweak source is incorporated. Historical projects and their reuse restrictions are recorded in [RESEARCH_HISTORICAL.md](RESEARCH_HISTORICAL.md).
