# Testing

## Verified checks

| Check | Status | Evidence |
| --- | --- | --- |
| Shared pressure-state transitions, release, cancellation, and invalid values | Verified through automated tests | `./scripts/test-core.sh` |
| Diagnostic Objective-C syntax and iPhone app build | Verified through automated build checks | Xcode Clang with `-Werror`; generic iPhoneOS destination |
| XS Max identity and jailbreak layout | Passed on physical hardware | `iPhone11,6`, arm64e, build `22H20`; Dopamine rootless, ElleKit 1.2, Sileo 2.5.1 |
| Rootless package installation through alpha45 | Passed on physical hardware | Installed with `dpkg`; PreferenceLoader entry appeared in Settings. Alpha47 is locally built and validated but still needs its device install check. |
| UIKit pressure values and native force driver | Passed on physical hardware | Diagnostic graph changed with pressure; runtime listed `_UIForceClickInteractionDriver`; values were UIKit force, not raw HID |
| Home Screen Safari quick actions | Passed on physical hardware | Firm press opened the native menu and the recorded long light hold did not; see [capture](docs/evidence/home-force-menu.png) |
| Classic preview probe | Passed on physical hardware | Peek presentation, pressure-driven expansion, and Pop commit observed in the diagnostic’s native preview path |
| Mainstream app behavior, keyboard, and other system controls | Partially tested on physical hardware | Owner reports the installed tweak is usable and pressure menus work in tested areas. Full per-app and per-control acceptance remains open. |
| Custom Home Screen animation removal | Passed on physical hardware | Alpha45 ran without the custom animation; owner reported better performance and accepted that version as usable |
| iOS 15–17 or other device models | Not tested | The current binary is guarded to one device/build |

## Remaining physical checks

Use the XS Max on build `22H20`. Record only locally and avoid retaining touch traces beyond what a test needs.

1. Compare a brief firm press with a prolonged light hold in Safari, Messages, Photos, and third-party context menus, with Haptic Touch fallback off.
2. Check Home Screen app/folder actions, scrolling, drag/rearrangement, and cancellation.
3. On the keyboard, check trackpad activation, cursor movement, text selection, and ordinary typing. Repeat with Haptic Touch fallback enabled.
4. Check Control Center modules, Lock Screen flashlight/camera, and notification previews individually.
5. Check Peek, Pop, native haptics, preview dismissal, and app-provided commit behavior in interfaces that expose them.
6. Change each preference while affected apps remain open; verify the live refresh or record when relaunch is needed.
7. Disable the tweak and confirm stock behavior returns; uninstall and verify no persistent system changes remain.
8. Measure activation delay, false activations, process CPU/memory, idle impact, and animation smoothness against a tweak-disabled baseline.

Do not mark these checks passed from class metadata, static analysis, or simulator behavior. Record each result as physical, static, automated, untested, or blocked by deployment. The current measurements and limits are summarized in [COMPATIBILITY.md](COMPATIBILITY.md).
