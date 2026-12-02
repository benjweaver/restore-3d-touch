# Testing

## Completed

| Check | Result | Evidence |
| --- | --- | --- |
| Pressure recognizer: light updates never activate, threshold transitions, release, cancellation, invalid values | Verified through automated tests | `./scripts/test-core.sh` |
| Diagnostic Objective-C syntax against iPhoneOS 27.2 SDK with warnings as errors | Verified through automated build checks | Xcode Clang `-Werror -fsyntax-only` |
| Diagnostic iPhone app build | Verified through automated build checks | `xcodebuild` iPhoneOS generic destination, code signing disabled |
| iOS 18.7 force firmware configuration | Verified through static analysis | [Research](RESEARCH_IOS18.md) |
| Exact primary device and jailbreak layout | Passed on physical hardware | iPhone11,6, build 22H20; Dopamine rootless, ElleKit 1.2, Sileo 2.5.1 |
| Rootless tweak package installation | Passed on physical hardware | `dpkg -i` completed through `0.1.0~alpha45`; PreferenceLoader entry appears in Settings |
| Alpha6 foreground preference restoration | Not tested | Original-driver restoration and foreground refresh built and installed; a controlled on-device toggle is pending |
| Modern context-menu preview and commit probe | Not tested | Diagnostic app now supplies a native preview and public commit delegate; a physical pressure test is pending |
| Modern force continuation after menu presentation | Not tested | Read-only driver trace installed in the diagnostic app; physical pressure input and action eligibility are pending |
| UIKit bridge-only Pop and post-Peek handoff | Not tested | Alpha41–43 are installed; the 22H20 native commit bridge and action-scrubbing gate are statically verified, but the newly covered app surfaces await controlled physical tests |
| Changing UIKit force values | Passed on physical hardware | Diagnostic graph/readout changes with touch; `maximumPossibleForce` 6.667 |
| Native force driver attachment in diagnostic | Passed on physical hardware | Runtime driver list includes `_UIForceClickInteractionDriver` when tweak switches are on and fallback is off |
| Native menu with force driver attached | Passed on physical hardware | Menu screenshot with force spike; activation timing and threshold remain unmeasured |
| Home Screen Safari quick actions with fallback off | Passed on physical hardware | Owner reported firm press opened and long light hold did not; native quick actions captured in [device screenshot](docs/evidence/home-force-menu.png) after one SpringBoard restart |
| SpringBoard crash check after icon-only hook | Passed on physical hardware | SpringBoard process running; no `SpringBoard-*.ips` crash report appeared after test |
| SpringBoard crash check after alpha43 system UI adapters | Passed on physical hardware | `sbreload` completed and no SpringBoard crash report was present after loading the Control Center, notification, and Lock Screen hooks |
| Remove custom Home Screen animation | Passed on physical hardware | Alpha45 installed and SpringBoard restarted without a recent crash report; the owner confirmed the animation-free version performs much better and is usable |
| Control Center container/detail force activation | Not tested | Alpha42 selects native style 4 at the verified delegate boundaries; brightness, volume, connectivity, and flashlight modules need separate physical checks |
| Lock Screen flashlight/camera force activation | Not tested | Alpha43 selects native style 4 for `CSProminentButtonControl`; light-hold rejection, firm activation, cancellation, animation, and force callbacks need physical checks |
| Notification short-look force expansion | Not tested | Native PlatterKit force-driver and completion chain are statically verified; short-look to long-look behavior needs physical testing |
| Legacy preview API callbacks | Passed on physical hardware | `_UIPreviewInteractionClassicImpl` selected; native preview and commit observed and logged |
| Legacy physical force provider | Passed on physical hardware | Live `_UIPreviewInteractionCompatibilityTouchForceProvider` remained active at preview preparation, presentation, and commit; its 22H20 `touchForce` getter calls `UITouch _unclampedForce` |
| Legacy native continuous animation | Passed on physical hardware | Owner reported preview growing continuously with pressure and matching the iOS 12 interaction; transition log shows presentation near force 3.0 and Pop near 5.5–6.2 |
| Legacy duration-only activation | Not tested | A gentle hold reached the presentation path only after provider force rose to about 3.0; a controlled force-capped hold still needs a separate trace |
| Device screen recording | Blocked by deployment limitations | `devicectl device capture screen-record` reports CoreDevice Screen Recording capability unsupported on this device; screenshots and local callback logs remain available |
| Diagnostic aggregate file write | Failed on physical hardware | Manually installed app's sandbox denies writing its Documents folder; local console record path under test |

## Physical XS Max, 18.7 checklist

The following acceptance checks still require controlled physical evidence:

1. Measure stationary light and firm presses separately, with peak normalized force, movement, menu timing, and sample rate.
2. Observe raw HID pressure independently if available and compare it with `UITouch.force`.
3. Repeat Home Screen quick actions across app and folder icons, while checking rearrangement and drag interactions.
4. Test light tap, scrolling, drag, ordinary typing, fallback re-enablement, sensitivity changes, preview animation, Peek, Pop, disable, and uninstall.
5. Measure activation latency, touch processing cost, CPU, memory, idle battery, and false activations on device.

Do not mark any of these passed from static class metadata or a simulator run.
