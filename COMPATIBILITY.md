# Compatibility and evidence

The table at the top is the project’s hardware/OS research target, not a claim that the tweak runs on every combination. Runtime injection is currently guarded to one exact device and build.

| Device | iOS 15 | iOS 16 | iOS 17 | iOS 18 |
| --- | --- | --- | --- | --- |
| iPhone 6s / 6s Plus | Target | — | — | — |
| iPhone 7 / 7 Plus | Target | — | — | — |
| iPhone 8 / 8 Plus | Target | Target | — | — |
| iPhone X | Target | Target | — | — |
| iPhone XS / XS Max | Target | Target | Target | Primary target |

## Verified environment

| Device and build | Jailbreak and injector | Package | Evidence status |
| --- | --- | --- | --- |
| iPhone XS Max `iPhone11,6`, arm64e, iOS 18.7 build `22H20` | Dopamine rootless, ElleKit 1.2 | `iphoneos-arm64`, Sileo-compatible rootless package | Installed and physically exercised; this is the only build accepted by the current runtime guard |
| Other devices and OS builds | Not inspected | Not verified | Stock behavior retained by the guard |

## Feature evidence on the primary device

| Feature | Status | Evidence and limits |
| --- | --- | --- |
| Physical pressure delivered through UIKit | Passed on physical hardware | Diagnostic showed changing `UITouch.force`, with `maximumPossibleForce` 6.667 and roughly 90–96 updates/s. This is UIKit output, not a raw HID trace. |
| Native force driver attachment | Passed on physical hardware | Runtime driver list included `_UIForceClickInteractionDriver` with Haptic Touch fallback disabled. |
| Home Screen quick actions | Passed on physical hardware | A firm press opened the Safari icon’s native menu; a long light hold did not in the recorded test. Other icons, folders, and drag conflicts need coverage. |
| Legacy Peek and Pop diagnostic probe | Passed on physical hardware | UIKit’s classic preview implementation presented and committed under pressure; the user observed continuous preview expansion. This validates the probe only. |
| Broader context-menu Peek and Pop | Partially validated on physical hardware | The tweak has native preview/commit routing and the owner reports it usable in tested interfaces. Each app must provide a compatible preview and commit path; broad app-by-app coverage remains incomplete. |
| Keyboard force trackpad | Implemented; physical coverage incomplete | Uses UIKit’s retained force gesture and suppresses a duration recognizer when fallback is off. Verify ordinary typing, cursor movement, and selection per keyboard context. |
| Control Center, Lock Screen, and notification adapters | Implemented; physical coverage incomplete | Hooks target retained native force paths. Individual controls, animations, cancellation, and false activation need physical checks. |
| iOS 15–17 and other hardware | Not tested | No compatibility adapters are enabled outside the exact iPhone11,6 / 22H20 build gate. |

The runtime driver state, class and selector analysis, and device results are documented in [iOS 18 research](RESEARCH_IOS18.md). Do not treat static analysis or a Simulator run as physical-device validation.
