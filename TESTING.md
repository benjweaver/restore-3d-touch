# Testing

## Verified checks

| Check | Status | Evidence |
| --- | --- | --- |
| Shared pressure state and device/OS eligibility | Verified through automated tests | Boundary, invalid-value, sanitizer, every allowlisted model, OS ceiling, and excluded-model cases in `./scripts/test-core.sh` |
| Diagnostic Objective-C syntax and iPhone app build | Verified through automated build checks | Xcode Clang with `-Werror`; generic iPhoneOS destination |
| XS Max identity and jailbreak layout | Passed on physical hardware | `iPhone11,6`, arm64e, build `22H20`; Dopamine rootless, ElleKit 1.2, Sileo 2.5.1 |
| Rootless package installation through alpha47 | Passed on physical hardware | Hash-matched install, Settings icon, alpha45 rollback artifact, and SpringBoard liveness verified over SSH |
| Alpha48 rootless package | Passed on physical hardware | Exact package hash `2cbce30d4bbc81dd8203d6d2366fbc9a78d371c0471ee0fa1c4409cdebbab5f5` installed; SpringBoard remained alive, no newer crash report appeared, and the owner accepted the tested interactions. |
| Alpha48 rootful package | Not tested; deferred to contributors | Requires Xcode 11.7 and matching legacy hardware; no rootful artifact or device result is part of this release |
| UIKit pressure values and native force driver | Passed on physical hardware | Diagnostic graph changed with pressure; runtime listed `_UIForceClickInteractionDriver`; values were UIKit force, not raw HID |
| Home Screen Safari quick actions | Passed on physical hardware | Firm press opened the native menu and the recorded long light hold did not; see [capture](docs/evidence/home-force-menu.png) |
| Classic preview probe | Passed on physical hardware | Peek presentation, pressure-driven expansion, and Pop commit observed in the diagnostic’s native preview path |
| Safari Peek/Pop and haptic | Passed on physical hardware | The owner confirmed pressure Peek, harder-pressure Pop, and the native Pop haptic with the accepted alpha48 package. |
| Keyboard force trackpad | Passed on physical hardware | The owner confirmed force activation and ordinary typing with pressure-only behavior enabled. |
| Control Center, Lock Screen, and notifications | Passed on physical hardware for tested controls | The owner confirmed the requested firm-press interactions while long light holds remained inactive. Broader per-control coverage remains open. |
| Custom Home Screen animation removal | Passed on physical hardware | Alpha45 ran without the custom animation; owner reported better performance and accepted that version as usable |
| Disable, rollback, uninstall, and reinstall recovery | Passed on physical hardware | Injection disabled cleanly, alpha47 restored, uninstall removed the package and all tweak/archive paths, and alpha48 reinstalled with hash-verified alpha47 rollback while SpringBoard remained alive. |
| iOS 13–17 or other device models | Not tested | Alpha48’s capability gate permits only genuine 3D Touch models and per-feature selectors; behavior still needs hardware evidence |

## Remaining physical checks

First rerun these checks on the XS Max after alpha48 installation, then repeat them on each added device/OS family. Record only locally and avoid retaining touch traces beyond what a test needs.

1. Extend the firm-versus-light comparison to Messages, Photos, and third-party context menus.
2. Expand Home Screen coverage to folders, scrolling, drag/rearrangement, and cancellation.
3. Repeat keyboard coverage with Haptic Touch fallback enabled and additional selection contexts.
4. Expand Control Center, Lock Screen, and notification coverage to every compatible control.
5. Check additional app-provided preview dismissal and commit pathways.
6. Change each preference while affected apps remain open; verify the live refresh or record when relaunch is needed.
7. Disable the tweak and confirm stock behavior returns; uninstall and verify no persistent system changes remain.
8. Measure activation delay, false activations, process CPU/memory, idle impact, and animation smoothness against a tweak-disabled baseline.

Do not mark these checks passed from class metadata, static analysis, or simulator behavior. Record each result as physical, static, automated, untested, or blocked by deployment. The current measurements and limits are summarized in [COMPATIBILITY.md](COMPATIBILITY.md).

The first alpha48 package attempted on December 3 asserted during SpringBoard startup
because its constructor queried UIKit's current trait collection before a main screen
existed. That package was rejected. The constructor-safe rebuild above moves capability
checks to live views; alpha47 remains the hash-verified rollback artifact.
