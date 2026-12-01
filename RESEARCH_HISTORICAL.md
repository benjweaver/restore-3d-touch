# Historical 3D Touch tweak research

Evidence levels here distinguish inspected source from package descriptions and user reports. Historical selectors are leads only; none has been verified on the iOS 18.7 target binary or device.

## FxxkHapticTouch (Michael Melita, 2024 rootless remake)

**Source inspected; high confidence about implementation.** The entire [tweak source](https://github.com/michaelmelita1/FxxkHapticTouch/blob/main/Tweak.x) hooks one instance method, `-[_UITouchDurationObservingGestureRecognizer minimumDurationRequired]`, returning `1000` (seconds). It never reads `UITouch.force`, a digitizer event, or any pressure field. The [injection filter](https://github.com/michaelmelita1/FxxkHapticTouch/blob/main/FxxkHapticTouch.plist) names `com.apple.UIKit`; the [Makefile](https://github.com/michaelmelita1/FxxkHapticTouch/blob/main/Makefile) requests Theos rootless packaging for `arm64 arm64e`; the [control file](https://github.com/michaelmelita1/FxxkHapticTouch/blob/main/control) identifies package `com.michaelmelita1.fxxkhaptictouch`, `iphoneos-arm64`, and a `mobilesubstrate` dependency. This is Haptic Touch duration suppression, not a pressure activation implementation. If force still activates menus with it installed, that pathway already exists independently and must be measured on each target OS.

The [developer repo](https://michaelmelita1.github.io/) advertises iOS 15–16; the [release post](https://www.reddit.com/r/jailbreak/comments/193kk4a/free_release_fxxkhaptictouch_rootless/) claims iOS 15–17 and credits MingChang137's older FLEX patch. Neither establishes iOS 18 behavior. Since the method is private, its name and signature must be checked in iOS 18.7 UIKitCore and at runtime before considering a scoped fallback control. Its global duration suppression would also conflict with the requested optional Haptic Touch fallback.

**License:** The [public repository tree](https://github.com/michaelmelita1/FxxkHapticTouch) contains no LICENSE file or license declaration. Public source does not itself grant reuse permission. Study the behavior, but do not copy its source into a released tweak without an explicit grant. The design idea is a single constant change and can be implemented independently if warranted.

## Orion (Andrew Wiik / ATWiiks, 2019)

**Source inspected; high confidence about code, no modern compatibility claim.** This is the [2019 Peek and Pop tweak](https://github.com/andrewwiik/Orion), not the unrelated [2021 all-in-one tweak called Orion](https://www.idownloadblog.com/2021/04/19/orion/) or the Theos Swift DSL. Its [source](https://github.com/andrewwiik/Orion/blob/master/Tweak.x) suppresses `-[_UITouchDurationObservingGestureRecognizer minimumDurationRequired]` by returning `200000000000.0`. It hooks `UILongPressGestureRecognizer` and tags recognizers whose action is `_handleMenuGesture:`. On tagged recognizers, it forces `UIGestureRecognizerStateBegan` when `UITouch.force > 2.5` at touch start, or above 2.5 after 0.15 seconds on move. It also sets minimum duration to `200000`, delay to zero, and delegate to `nil`. For the named `com.apple.UIKit.PreviewPlatterPan` recognizer, it ends the gesture and invokes `_UIPreviewPlatterPresentationController` when `touch.force > 5.6` after 0.35 seconds. Other hooks modify `_UIContextMenuStyle`, platter layout and pan internals, animation timing, and feedback parameters. The [package listing](https://repo.packix.com/package/com.atwiiks.orion) targets iOS 13.0–13.4.

The code shows a historical pressure based route into iOS 13 context menus and platter commits, but uses fixed absolute force thresholds, time gates, broad UIKit hooks, and private presentation methods. These are research leads, not code to port blindly to iOS 18.7.

**License:** The [repository's license summary](https://github.com/andrewwiik/Orion) says the code may be used for learning and personal projects, but not in anything publicly released or sold. Do not incorporate its code into this public project. The restrictions also mean it is not an open-source license, despite the readable source.

## Sunflower (LaughingQuoll, 2019)

**Package description inspected; implementation unverified.** [Chariz's package page](https://chariz.com/get/sunflower/) says Sunflower disables Haptic Touch and re-enables pressure gestures on 3D Touch hardware, for iOS 13.0–13.7. [Package metadata](https://www.ios-repo-updates.com/repository/chariz/package/com.laughingquoll.sunflower/) identifies `com.laughingquoll.sunflower` version 1.1, `iphoneos-arm`, and a `mobilesubstrate` dependency. I did not locate public source or a license. A [contemporary report](https://ijunkie.com/jailbreak-tweak-restores-3d-touch-iphone-ios-13/) says it did not restore Peek and Pop, but this is secondary evidence. Exact hooks and actual behavior require examination of the package binary; do not reuse source or infer iOS 18 applicability from the advertisement.

## Original FxxkHapticTouch (MingChang137 FLEX patch)

**Attribution supported; source and exact patch unverified.** The [rootless remake's README](https://github.com/michaelmelita1/FxxkHapticTouch) points to an older BigBoss depiction, and its [release post](https://www.reddit.com/r/jailbreak/comments/193kk4a/free_release_fxxkhaptictouch_rootless/) credits MingChang137. I could not verify the original FLEX patch payload. Its exact hook, license, and behavior remain unknown; the remake is evidence only of its author's interpretation.

## BringBackTheGlass (SparkDev)

**Historical reports only.** User reports associate [BringBackTheGlass](https://www.reddit.com/r/jailbreak/comments/kys4qb) with restoring the old text magnifier/cursor experience on iOS 13–14. I found no public source, package page, or license, and it is absent from [SparkDev's current 67-package listing](https://www.sparkdev.me/jb). No verified pressure or keyboard hook follows from those reports. Treat it as a behavior reference, not an implementation dependency.

## Related projects and exclusion decisions

- [Peekable source](https://github.com/ryannair05/Peekable/blob/master/Tweak.xm) hooks `MGGetBoolAnswer` for force capability and `UITouch` pressure internals, but manufactures pressure from HID digitizer **density, major radius, and quality**. Its [repository](https://github.com/ryannair05/Peekable) is GPL-3.0, yet the synthetic pressure approach conflicts with the project's physical-pressure requirement. Its private API names are historical leads only.
- [PeekPop](https://github.com/marmelroy/PeekPop) explicitly estimates pressure from `UITouch.majorRadius` on devices without force hardware. It is not a candidate input implementation.
- [AnyKeyTrackpad's package page](https://havoc.app/package/anykeytrackpad) describes extending the long-press Space-key trackpad gesture to other keys. This does not establish physical pressure activation or a suitable keyboard hook.
- [NoTrackpadDelay discussion](https://www.reddit.com/r/jailbreak/comments/gubml6) suggests a delay existed in older keyboard force activation, but this is unverified user evidence.

## Direct implications for the iOS 18.7 investigation

1. Test whether `_UITouchDurationObservingGestureRecognizer` still exists, whether its duration is consulted by context menus, and whether pressure independently triggers activation. A successful FxxkHapticTouch installation would prove neither by itself.
2. On a physical XS Max, compare `UITouch.force` and maximum force under light hold, fast firm press, and stationary pressure ramp. Historical absolute thresholds (2.5 and 5.6) cannot be assumed valid.
3. Inspect current context-menu recognizer ownership and commit pathway before selecting hooks. Orion's iOS 13 platter methods and `_handleMenuGesture:` selector are unverified for iOS 18.7.
4. Keep implementation original unless a source with a compatible explicit license is found. Attribute researched projects in project documentation.
