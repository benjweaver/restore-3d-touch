# Compatibility and evidence

The source and runtime eligibility matrix covers every iPhone with physical 3D Touch on the OS releases where Apple replaced or removed its system behavior. The release artifact is rootless. Rootful remains an unbuilt contributor target requiring Xcode 11.7 and matching test hardware. “Experimental” means the compatibility guards permit the combination, not that it has passed a build or physical test.

| Device | Product identifiers | iOS 13–15 | iOS 16 | iOS 17–18 |
| --- | --- | --- | --- | --- |
| iPhone 6s / 6s Plus | `iPhone8,1`, `iPhone8,2` | Experimental | — | — |
| iPhone 7 / 7 Plus | `iPhone9,1`–`iPhone9,4` | Experimental | — | — |
| iPhone 8 / 8 Plus | `iPhone10,1/2/4/5` | Experimental | Experimental | — |
| iPhone X | `iPhone10,3`, `iPhone10,6` | Experimental | Experimental | — |
| iPhone XS / XS Max | `iPhone11,2/4/6` | Experimental | Experimental | Experimental; 0.1.4 tested on XS Max 18.7 |

## Verified environment

| Device and build | Jailbreak and injector | Package | Evidence status |
| --- | --- | --- | --- |
| iPhone XS Max `iPhone11,6`, arm64e, iOS 18.7 build `22H20` | Dopamine rootless, ElleKit 1.2 | `iphoneos-arm64` rootless | 0.1.4 installed with SHA-256 `45f21d888b31fa8807be8676d2dcb477701cc331e6e2a189e1ac5d328847fe97` alongside AltList 1.0.11; the owner used its Excluded Apps picker, icon, and Test 3D Touch page. 0.1.2 was reported working after a SpringBoard restart, and 0.1.1 was accepted for the tested interactions listed in [testing](testing.md) |
| Other listed combinations | Jailbreak-specific | Rootful or rootless as appropriate | Not tested; missing classes/selectors fail open per feature |

## Feature evidence on the primary device

| Feature | Status | Evidence and limits |
| --- | --- | --- |
| Physical pressure delivered through UIKit | Passed on physical hardware | Diagnostic showed changing `UITouch.force`, with `maximumPossibleForce` 6.667 and roughly 90–96 updates/s. This is UIKit output, not a raw HID trace. |
| Native force driver attachment | Passed on physical hardware | Runtime driver list included `_UIForceClickInteractionDriver` with Haptic Touch fallback disabled. |
| Home Screen quick actions | Passed on physical hardware | A firm press opened the Safari icon’s native menu; a long light hold did not in the recorded test. Other icons, folders, and drag conflicts need coverage. |
| Legacy Peek and Pop diagnostic probe | Passed on physical hardware | UIKit’s classic preview implementation presented and committed under pressure; the user observed continuous preview expansion. This validates the probe only. |
| Safari context-menu Peek and Pop | Passed on physical hardware | The owner confirmed pressure Peek, harder-pressure Pop, and native Pop haptic. Other apps still depend on their own compatible preview and commit paths. |
| Keyboard force trackpad | Passed on physical hardware | The owner confirmed force activation and ordinary typing with the accepted pressure-only configuration. |
| Control Center, Lock Screen, and notification adapters | Passed on physical hardware for tested controls | The owner confirmed the requested firm-press interactions and that long light holds did not substitute for pressure. Broader control-by-control coverage remains open. |
| iOS 13–17 and other hardware | Not tested | Version 0.1.4 enables capability-driven adapters, but no physical result is recorded yet. |

## Package variants

- Rootless: `iphoneos-arm64`, `/var/jb`, iOS 15–18, modern arm64e ABI; locally built and automatically validated.
- Rootful contributor target: `iphoneos-arm`, `/Library`, iOS 13–18, arm64 and legacy arm64e. Building the iOS 13-compatible XS slice requires Xcode 11.7. No rootful artifact or physical result is part of this release.
- The iPhone SE (1st generation), XR, iPhone 11 and later, iPads, unknown models, iOS 12 and earlier, and iOS 19 and later fail the eligibility gate and retain stock behavior.

The runtime driver state, class and selector analysis, and device results are documented in [iOS 18 research](research/ios18.md). Do not treat static analysis or a Simulator run as physical-device validation.
