# Testing

## Verified checks

| Check | Status | Evidence |
| --- | --- | --- |
| Interaction policy and device/OS eligibility | Verified through automated tests | Sensitivity, Pop policy, system activation styles, sanitizer, every allowlisted model, OS ceiling, and excluded-model cases in `./scripts/test-core.sh` |
| Diagnostic Objective-C syntax and iPhone app build | Verified through automated build checks | Xcode Clang with `-Werror`; generic iPhoneOS destination |
| XS Max identity and jailbreak layout | Passed on physical hardware | `iPhone11,6`, arm64e, build `22H20`; Dopamine rootless, ElleKit 1.2, Sileo 2.5.1 |
| Rootless package installation through alpha47 | Passed on physical hardware | Hash-matched install, Settings icon, alpha45 rollback artifact, and SpringBoard liveness verified over SSH |
| 0.1.0 rootless package | Passed on physical hardware | The accepted source was packaged as `0.1.0`, installed with device-side hash `7f23e219d56997c69088326bc6b09ce77327390238fac2ce46b14bab061b0451`, and loaded with SpringBoard alive and no newer crash report. The owner accepted the same functional build before the metadata-only promotion. |
| 0.1.0 rootful package | Not tested; deferred to contributors | Requires Xcode 11.7 and matching legacy hardware; no rootful artifact or device result is part of this release |
| 0.1.1 rootless package | Passed on physical hardware | Installed the final package with matching host/device SHA-256 `f715ed418c86f6b7d672cfdc0faaec2a4ba07858fb637719a1a315e9d5694589`; SpringBoard remained alive, no new crash report appeared, and the accepted 0.1.0 package is retained as rollback. |
| 0.1.1 rootful package | Not built or tested; deferred to contributors | Requires Xcode 11.7 and matching legacy hardware; no rootful artifact is included in the release. |
| 0.1.2 rootless package | Passed on physical hardware | A `0.1.2~test1` build with the same source installed over 0.1.1, SpringBoard restarted and stayed up with no new crash report, and the owner reported it working. The final package then installed with matching host/device SHA-256 `334ef726b04238c235bca0d95def72ddcf86da53d9deae8b1f71adfc488e7b9e`. After the owner accepted it, `mark-known-good.sh` made 0.1.2 the device rollback package, verified on the device by the same SHA-256. Disable, rollback, and uninstall were not re-run on the device for this version; the deployment tests exercise them against a stand-in device. |
| 0.1.2 rootful package | Not built or tested; deferred to contributors | Same status as 0.1.1. |
| 0.1.4 rootless package | Passed on physical hardware | Only the Settings bundle changed since 0.1.2; the tweak and core code are identical. Test builds of the same source were installed with AltList 1.0.11; the owner used the AltList Excluded Apps picker, chose the icon, and Peeked and Popped the test image, with the tweak's log recording each Pop at UIKit's stage 3. The final package installed with matching host/device SHA-256 `45f21d888b31fa8807be8676d2dcb477701cc331e6e2a189e1ac5d328847fe97`. Known issue: dismissing a Pop on the test page rarely returns Settings to an unrelated page (the owner saw iOS's counterfeit-headphones notice); it is mostly fixed by showing Pop as an overlay instead of a presented screen. After the owner accepted it, `mark-known-good.sh` made 0.1.4 the device rollback package, verified on the device by the same SHA-256. |
| 0.1.4 rootful package | Not built or tested; deferred to contributors | Same status as 0.1.1. |
| 0.1.5 rootless package | Passed on physical hardware | The first build under `dev.benjweaver.native3dtouch`; tweak and Settings source match 0.1.4 apart from the IDs. A first 0.1.5 build was installed in place of 0.1.4 and the owner reported it working. The final package adds `Conflicts`/`Replaces` on `org.restore3dtouch.native` and a settings-migrating `postinst`: with 0.1.4 reinstalled and Sensitivity set to Firm, `apt-get install` of the final package removed 0.1.4, carried the setting over, and the settings page showed Firm. Host/device SHA-256 `387e485526d1d11d8127d2f2b7c5e6168f86b2a46ce70ccab90790b722a61046`; no new crash report; made the device rollback package. Earlier rows are builds under the old ID, `org.restore3dtouch.native`, whose releases were withdrawn. |
| 0.1.5 rootful package | Not built or tested; deferred to contributors | Same status as 0.1.1. |
| UIKit pressure values and native force driver | Passed on physical hardware | Diagnostic graph changed with pressure; runtime listed `_UIForceClickInteractionDriver`; values were UIKit force, not raw HID |
| Home Screen Safari quick actions | Passed on physical hardware | Firm press opened the native menu and the recorded long light hold did not; see [capture](evidence/home-force-menu.png) |
| Classic preview probe | Passed on physical hardware | Peek presentation, pressure-driven expansion, and Pop commit observed in the diagnostic’s native preview path |
| Safari Peek/Pop and haptic | Passed on physical hardware | The owner confirmed pressure Peek, harder-pressure Pop, and the native Pop haptic with the accepted release candidate. |
| Native Light, Medium, and Firm sensitivity | Passed on physical hardware | The owner confirmed all three presets work after the tweak was changed to feed Apple's retained force classifier and preview recognizer. The expected Light < Medium < Firm pressure ordering works on the iPhone XS Max; identical feel to an iOS 12 device has not been tested side by side. |
| Keyboard force trackpad | Passed on physical hardware | The owner confirmed force activation and ordinary typing with pressure-only behavior enabled. |
| Control Center, Lock Screen, and notifications | Passed on physical hardware for tested controls | The owner confirmed the requested firm-press interactions while long light holds remained inactive. Broader per-control coverage remains open. |
| Custom Home Screen animation removal | Passed on physical hardware | Alpha45 ran without the custom animation; owner reported better performance and accepted that version as usable |
| Disable, rollback, uninstall, and reinstall recovery | Passed on physical hardware | Injection disabled cleanly, alpha47 restored, uninstall removed the package and all tweak/archive paths, and the accepted build reinstalled with hash-verified alpha47 rollback while SpringBoard remained alive. |
| Dopamine duplicate-app recovery | Passed on physical hardware | Removed 21 stale rootless diagnostic deployments, then found and removed a second Xcode/user-container installation. Rebuilt the app cache, verified no diagnostic bundle, registration, or matching bundle ID remained, and the owner confirmed Dopamine's next jailbreak preflight completed successfully. |
| iOS 13–17 or other device models | Not tested | Version 0.1.4’s capability gate permits only genuine 3D Touch models and per-feature selectors; behavior still needs hardware evidence |

## Automated policy coverage

- `InteractionPolicyTests` verifies every sensitivity multiplier, normalized Pop
  decisions, invalid maximum-force handling, historical-stage timing, and
  OS-gated activation-style mappings.
- Package validation requires the retained native classifier and preview
  sensitivity hooks, alongside the compatibility adapter for the modern force
  driver that does not consume Apple's multiplier.
- Release validation requires the simplified main Settings page, Features and
  Advanced plists, and the absence of removed diagnostic, Safari-only, and
  UIKit-labeled controls.
- Sensitivity behavior still requires physical confirmation because host tests
  cannot produce digitizer pressure.

## Remaining physical checks

Repeat these checks on each added device/OS family. Record only locally and avoid retaining touch traces beyond what a test needs.

1. Extend the firm-versus-light comparison to Messages, Photos, and third-party context menus.
2. Expand Home Screen coverage to folders, scrolling, drag/rearrangement, and cancellation.
3. Repeat keyboard coverage with Haptic Touch fallback enabled and additional selection contexts.
4. Expand Control Center, Lock Screen, and notification coverage to every compatible control.
5. Check additional app-provided preview dismissal and commit pathways.
6. Change each preference while affected apps remain open; verify the live refresh or record when relaunch is needed.
7. Disable the tweak and confirm stock behavior returns; uninstall and verify no persistent system changes remain.
8. Measure activation delay, false activations, process CPU/memory, idle impact, and animation smoothness against a tweak-disabled baseline.

Do not mark these checks passed from class metadata, static analysis, or simulator behavior. Record each result as physical, static, automated, untested, or blocked by deployment. The current measurements and limits are summarized in [compatibility](compatibility.md).

The first alpha48 package attempted on December 3 asserted during SpringBoard startup
because its constructor queried UIKit's current trait collection before a main screen
existed. That package was rejected. The constructor-safe rebuild above moves capability
checks to live views; alpha47 remains the hash-verified rollback artifact.
