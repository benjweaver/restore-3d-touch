# Compatibility and evidence

Hardware and OS rows below are targets, not claims that a jailbreak, injector, or tweak works there.

| Device | iOS 15 | iOS 16 | iOS 17 | iOS 18 |
| --- | --- | --- | --- | --- |
| iPhone 6s / 6s Plus | Target | — | — | — |
| iPhone 7 / 7 Plus | Target | — | — | — |
| iPhone 8 / 8 Plus | Target | Target | — | — |
| iPhone X | Target | Target | — | — |
| iPhone XS / XS Max | Target | Target | Target | Primary target |

| Environment | Jailbreak | Injector | Package scheme | Status |
| --- | --- | --- | --- | --- |
| XS Max, iOS 18.7 build 22H20 | Dopamine rootless, installed | ElleKit 1.2 | `iphoneos-arm64` | Alpha6 package installed with `dpkg`; diagnostic and Home Screen force paths observed on earlier builds |
| Secondary targets | Not inspected | Not inspected | Not inspected | Research pending |

| Feature | XS Max, iOS 18.7 status | Basis |
| --- | --- | --- |
| Continuous `UITouch.force` in diagnostic | Passed on physical hardware | Changing graph and numeric values, `maximumPossibleForce` 6.667 |
| Native force click driver in diagnostic | Passed on physical hardware | Runtime `allDrivers` shows `_UIForceClickInteractionDriver` with fallback switch off |
| Native menu presentation with force driver | Passed on physical hardware | Menu screenshot and force spike; precise threshold timing is unmeasured |
| Home Screen quick actions via tweak | Passed on physical hardware for Safari icon | Firm press opened native menu with fallback off; long light hold did not in the first test; [device screenshot](docs/evidence/home-force-menu.png) |
| UIKit menus outside Home Screen and diagnostic | Not tested | Alpha6 adds an opt-in UIKit filter, initially limited to Safari; app validation pending |
| Legacy Peek and Pop probe | Passed on physical hardware | `_UIPreviewInteractionClassicImpl` reached native presentation near provider force 3.0 and Pop near 5.5–6.2; owner reported the preview expanded continuously with pressure |
| System-wide legacy Peek and Pop | Not tested | Only the isolated diagnostic probe registers the legacy API; no system hook installed |
| Keyboard, Lock Screen, Control Center, notifications | Not tested | No hooks installed |
| iOS 15–17 | Verified through static analysis only where documented | No secondary device test |

The compatibility rows are targets, not a system-wide support claim. iOS 18.7 binary analysis is recorded in [RESEARCH_IOS18.md](RESEARCH_IOS18.md).
