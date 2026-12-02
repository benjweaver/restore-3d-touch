# iOS 18.7 legacy Peek and Pop path

## Evidence scope

- Target: iPhone XS Max (`iPhone11,6`) iOS 18.7 build `22H20`, arm64e dyld shared cache from the Apple restore IPSW. The cache is `firmware/extracted/22H20__iPhone11,6/dyld_shared_cache_arm64e` with adjacent subcaches.
- Analyzed image: `research/firmware/ios18/extracted/UIKitCore`; SHA-256 `ef15d9cf96fe88763d9c31a8f7666ed00b8fdf191b0b2c8d8153d40f9bb7e41b`.
- Method addresses below are *unslid* cache addresses, enumerated with `ipsw class-dump ... --re -V` and checked with `ipsw dyld disass ... --vaddr`. Runtime behavior below comes from the parent agent's diagnostic on this physical device; it is identified separately.

## Runtime observation to explain

The diagnostic found `_UIViewControllerPreviewingContext -> _UIPreviewInteractionController -> UIPreviewInteraction -> _UIPreviewInteractionClassicImpl`. A firm press produces Peek and Pop. A gentle hold of about four seconds also produced a visible Peek. Setting `minimumPressDuration=1000` on the controller's two `_UIPreviewInteractionGestureRecognizer`s eliminated that visible gentle Peek in one test, but a `viewControllerForLocation:` callback still occurred. A subsequent controlled run logged that callback at `UITouch.force=1.233`, normalized force `0.185`, elapsed `7.240 s`; other callbacks occurred at `1.167` and `2.533`. Those are *preparation* callbacks, not a measurement of visible Peek. A later live trace recorded the compatibility provider at force `1.567` on preview request at `2.77 s`, then at force `3.017` on `_presentPreviewViewControllerIfNeeded` at `10.91 s`. The probe view's last force was only `1.617` because its touch callbacks had stopped; the compatibility provider continued reading its retained touch. This particular long-hold presentation is consistent with real pressure eventually crossing the fixed Peek threshold of about 3.0, and provides no evidence of a timer or synthetic force.

## Preview recognizers are driven by classic state transitions

`_UIPreviewInteractionGestureRecognizer` subclasses `UILongPressGestureRecognizer`, but its `touchesBegan:withEvent:` (0x186579de8) and `touchesMoved:withEvent:` (0x186579dec) each return immediately. Its `recognize` (0x186579d44) sets `state=3` (Began) only when currently Possible. `_UIPreviewInteractionController -previewInteractionShouldBegin:` (0x18659ea30) calls `recognize` on the reveal recognizer after preview preparation succeeds. `-previewInteraction:didUpdatePreviewTransition:ended:` (0x18659eaec) calls `recognize` on the preview recognizer when the native transition ends. The controller's initializer (0x18659e3bc) sets both recognizers' `minimumPressDuration` to zero.

**Inference:** These recognizers primarily expose state and gesture relationships for the native preview transition. The long-press superclass and the live result after changing `minimumPressDuration` mean their duration property may still affect the gesture arena; absence of a `touchesBegan:` implementation alone does not prove that the property has no effect. It is not yet a safe timer kill switch.

## Exact synthetic-force branch

`_UIPreviewInteractionClassicImpl -setDelegate:` (0x1865aa79c):

1. Checks whether the delegate responds to `_previewInteractionShouldAutomaticallyTransitionToPreviewAfterDelay:` (0x1865aa85c–0x1865aa884), storing that in flag bit 3.
2. Checks `_previewInteractionHighlighterForPreviewTransition:` (0x1865aa888–0x1865aa8b0), storing that in bit 4.
3. If bit 4 is **clear**, constructs `_UIPreviewInteractionCompatibilityTouchForceProvider` (0x1865aa8e0–0x1865aa91c).
4. If bit 4 is **set**, constructs `_UIPreviewInteractionGestureRecognizerTouchForceProvider` with a configuration block (0x1865aa920–0x1865aa9a4).
5. That block, `___48-[_UIPreviewInteractionClassicImpl setDelegate:]_block_invoke` (0x1865aaa20), sends `_previewInteractionShouldAutomaticallyTransitionToPreviewAfterDelay:` only when bit 3 is set (0x1865aaa54–0x1865aaa94). If it returns true, the block sends `setAutomaticTouchForce:3.5` to the force recognizer (0x1865aaa94–0x1865aaaa8). Otherwise it sends `setAutomaticTouchForce:0`.

`UITouchForceGestureRecognizer -initWithTarget:action:` (0x18622da60) initializes `automaticTouchForceDuration` to `0.5` seconds (0x18622db0c–0x18622db14). Its `-_evaluateAutomaticTouchForceForTimeInterval:actualTouchForce:` (0x18622e748) returns the greater of the measured force and `automaticTouchForce * (elapsed / duration)` when automatic force is positive. `-_updateForContinuousEvaluation:` (0x18622e6d8) passes that result into gesture evaluation. Thus, if enabled, this branch synthesizes a force ramp reaching `3.5` in about half a second. The `3.5` is a *force target*, not a 3.5-second timer.

The selector is declared optional in `UIPreviewInteractionDelegatePrivate` in this cache. A complete UIKitCore class dump found the selector in that protocol but no class method implementation, and `_UIPreviewInteractionController` does not list it. The same controller does not list `_previewInteractionHighlighterForPreviewTransition:`. **Passed on physical hardware for this diagnostic path:** Runtime setup logged `impl=_UIPreviewInteractionClassicImpl`, `systemProvider=_UIPreviewInteractionCompatibilityTouchForceProvider`, `customProvider=_UIPreviewInteractionCompatibilityTouchForceProvider`, `delegate=_UIPreviewInteractionController`, `syntheticDelayDelegate=0`, and `highlighterDelegate=0`. Thus, this actual instance did **not** take the 3.5 synthetic-force branch. Other process and application paths still require inspection. Do not hook `setAutomaticTouchForce:` globally based on this finding.

`_UIPreviewInteractionCompatibilityTouchForceProvider -initWithView:` (0x186586bcc) adds a non-canceling `_UITouchesObservingGestureRecognizer` when `[UIDevice currentDevice] _supportsForceTouch` returns true (0x186586c28–0x186586ca8). Its `-touchForce` (0x186586d78) tail-calls `-[UITouch _unclampedForce]`. No duration-derived pressure appears in this provider's getter.

The provider holds `UITouch *_currentTouch` at ivar offset 0x18, as verified by class dump. `-_handleTouchObservingGestureRecognizer:` (0x186586f14) stores a touch from its observer recognizer on state 1 (0x186587010–0x186587040) and clears it on states 3, 4, or 5 (0x186587044–0x186587088). A diagnostic can resolve the ivar by name with `class_getInstanceVariable` and `object_getIvar` and log the same touch object's identity, phase, timestamp, `force`, and `_unclampedForce` at preparation and presentation. Runtime ivar lookup avoids embedding offset 0x18 in tweak code.

There is a **second, distinct synthetic-force entry point**: `_UIPreviewInteractionClassicImpl -_startPreviewAtLocation:inCoordinateSpace:` (0x1865aab60) constructs `_UIPreviewInteractionSimulatingTouchForceProvider` with constant force `3.5` (0x1865aab94–0x1865aabd0) and replaces the active provider. The runtime setup log establishes the provider *initially*, not for the full touch lifecycle. If a separate duration gesture invokes this method later, a visible gentle-hold Peek could result even though the automatic-force configuration block is inactive. This is a hypothesis until the method call and provider switch are observed during a controlled hold. A targeted hook at this method may be the narrow timer suppression point **only if** runtime tracing confirms that causal path; it must not suppress legitimate programmatic previews without checking the caller and interaction context.

`ipsw dyld xref` found no direct call edge to 0x1865aab60 within UIKitCore; Objective-C message dispatch generally uses selector references, so this absence does not establish that it is uncalled. Diagnostic-only read-only hooks can observe `-_startPreviewAtLocation:inCoordinateSpace:` (return `void`, `CGPoint` and object arguments) and `-_presentPreviewViewControllerIfNeeded` (0x1865abca4, return `void`, no explicit arguments). Their wrappers should log method entry and active provider, then call the original unconditionally. Mutation or suppression remains unwarranted until causal timing is measured.

`-_presentPreviewViewControllerIfNeeded` itself has no explicit state-2 check at entry. It checks prepared highlighter at offset 0x58, absence of an existing view-controller helper at offset 0x60, and a delegate flag before presentation (0x1865abcc8–0x1865abce0). The verified call from `-_updateInteractionStateRecognizerForTouchForce:...` occurs on the state-2 path, but other dynamic Objective-C callsites are not excluded by current static evidence.

## Native force-state transitions

`_UIPreviewInteractionClassicImpl -_updateForContinuousEvaluation:` (0x1865aafd0) obtains provider `touchForce` and updates `_UIPreviewInteractionStateRecognizer` through `-_updateInteractionStateRecognizerForTouchForce:atTimestamp:withCentroidAtLocation:` (0x1865ab080). The recognizer's `-evaluateWithTouchForce:atTimestamp:withCentroidAtLocation:` is at 0x186583ef0.

The state recognizer's initializer (0x186583bd0) stores `180.0` at `_standardThreshold` (offset 0xb0), `320.0` at `_strongThreshold` (offset 0xb8), `600.0` at `_popOffsetInitial` (offset 0x40), and `0.075` at `_minimumPreviewDuration` (offset 0x110). `_UIPreviewInteractionClassicImpl -_prepareForInteractionIfNeeded` (0x1865aad98) overrides the minimum preview duration to `0.2` and sets `shouldDelayReveal` when the private highlighter delegate method is absent (bit 4 clear; 0x1865aade4–0x1865aadf4). `reset` (0x1865841ec) sets `_revealThreshold` to `70.0` when `shouldDelayReveal` is true, and `_hintAndPeekInterval` to `0.2`. It sets `_saturationForce` from the current touch's `_maximumPossiblePressure` when available, otherwise a cache constant (0x1865842f8–0x18658433c). These floating constants were read directly from cache data at 0x186c924f0, 0x186c8a6d8, and 0x186c78fb0. `-_denormalizedTouchForceValue:` (0x1865843c0) scales incoming force by 60 and `__AXSForceTouchSensitivity()`. Consequently the `180` threshold is approximately `UITouch` force `3.0` when the multiplier is `1.0`; the actual multiplier and reported force require runtime measurement.

In `evaluate...`, state 0 advances to state 1 only after both the hint interval and the reveal force threshold (0x186584000–0x186584180). State 1 advances to state 2 when the current force reaches `_standardThreshold` (0x186584184–0x1865841e8). State 2 advances to state 3 on a pressure-derived pop threshold (0x186584044–0x186584158); this threshold has time-dependent offset decay. `_UIPreviewInteractionClassicImpl -_updateInteractionStateRecognizer...` calls `previewInteractionShouldBegin:` at state 1, which prepares the preview controller and recognizes the reveal gesture (0x1865ab170–0x1865ab1d4). It maps state 2 to `previewInteraction:didUpdatePreviewTransition:ended:` and `_presentPreviewViewControllerIfNeeded` (0x1865ab234–0x1865ab2d0), and state 3 to `previewInteraction:didUpdateCommitTransition:ended:` (0x1865ab354–0x1865ab3b4). The controller's commit callback calls `commitInteractivePreview` (0x18659eb94–0x18659ebf8). These are native preview, animation, and commit pathways.

The physical diagnostic's `viewControllerForLocation:` callback near `UITouch.force=1.167` is consistent with the *state 1 reveal threshold* `70 / 60 = 1.1667` if the accessibility multiplier is 1.0. This callback is preview preparation, not evidence that the preview was visibly presented. Trace `previewInteraction:didUpdatePreviewTransition:ended:` and `_presentPreviewViewControllerIfNeeded` to identify actual Peek. The diagnostic also recorded a preparation callback at 7.24 seconds and force 1.233 while the recognizers' `minimumPressDuration` was 1000; that timing likewise does not establish a timer-based Peek.

**Static and physical-device conclusion for the diagnostic path, high confidence:** The inspected state recognizer does not advance from light pressure to Peek solely because 3.5–4 seconds elapse. Its Peek comparison uses provider force against `_standardThreshold`; only Pop has a visibly decaying force threshold. The observed long hold reached `3.017` physical provider force at presentation, matching the roughly `3.0` threshold. This does not establish behavior across other apps and processes, but the diagnostic's gentle-hold Peek does not require a timer explanation.

## Narrow timer-control decision

No timer hook is justified yet. The live diagnostic has already confirmed the classic delegate and initial compatibility provider, with both private delegate selectors absent. Next log, for the *same* `UIPreviewInteraction` instance: whether `_startPreviewAtLocation:inCoordinateSpace:` is called; active provider class at presentation; actual `UITouch.force` and provider `touchForce` over time; state recognizer `currentState`; and `previewInteraction:didUpdatePreviewTransition:ended:` timing. Compare light hold, firm press, and the `minimumPressDuration=1000` variant. Log only local diagnostic values and disable afterward.

If the configuration block is active and `automaticTouchForce` is nonzero, the narrow policy is to prevent the legacy preview *delegate* from opting into `_previewInteractionShouldAutomaticallyTransitionToPreviewAfterDelay:` (return false for the targeted preview interaction) while leaving physical force delivery and state transitions untouched. A targeted post-configuration reset of that specific force recognizer's `automaticTouchForce` to zero is a fallback when the delegate cannot be safely altered. Neither candidate should be shipped without verifying the live class, method signature, and pressure-only Peek/Pop after the change. If the compatibility provider is active, that branch's automatic force is irrelevant; investigate the measured trace instead.

## Reproduction commands

```sh
ipsw class-dump firmware/extracted/22H20__iPhone11,6/dyld_shared_cache_arm64e /System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore --class '^_UIPreviewInteractionClassicImpl$' --re -V --no-color
ipsw class-dump firmware/extracted/22H20__iPhone11,6/dyld_shared_cache_arm64e /System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore --proto '^UIPreviewInteractionDelegatePrivate$' --re -V --no-color
ipsw dyld disass firmware/extracted/22H20__iPhone11,6/dyld_shared_cache_arm64e --vaddr 0x1865aa79c --count 200 --no-color
ipsw dyld disass firmware/extracted/22H20__iPhone11,6/dyld_shared_cache_arm64e --vaddr 0x186583ef0 --count 190 --no-color
```

## Bridge to modern context menus in 22H20

`UIContextMenuInteraction` owns `_UIClickPresentationInteraction *_presentationInteraction` at ivar offset `0x28`. Its `-clickPresentationInteraction:presentationForPresentingViewController:` (`0x186ab0d64`) fulfills the application's configuration, checks `isPresentable`, then constructs `_UIContextMenuPresentation` with the app's configuration and style (`0x186ab1234–0x186ab1258`). The presentation's initializer (`0x18678ef40`) reads the configuration's `previewViewController`, creates `_UIContextMenuPreviewPresentationController` (`0x18678eff4–0x18678f01c`), and installs `_UIContextMenuPresentationAnimation` as its appearance and disappearance transitions (`0x18678f0b8–0x18678f108`). It sets the platter view as `customViewForTouchContinuation` (`0x18678f098–0x18678f0b0`). This is a native modern preview path, without needing to recreate an application's preview controller.

The legacy `_UIPreviewInteractionClickImpl` is a separate adapter: it owns `_UIClickInteraction` instances for preview and commit (ivars `0x48` and `0x50`; `-initWithView:previewInteraction:` at `0x1861a748c`). No direct modern-to-legacy call edge has been verified. Reusing `_UIPreviewInteractionClassicImpl` inside a standard context menu would require an unverified adapter and could compete with the existing click interaction.

The existing modern force driver already reports continuous *source-highlight* progress. `_UIClickPresentationInteraction -clickDriver:didUpdateHighlightProgress:` (`0x1865ae890`) prepares its active effect and sends `updateWithProgress:` (`0x1865ae8b4–0x1865ae920`); its `_prepareInteractionEffect` (`0x1865b04a4`) asks `UIContextMenuInteraction` for the application's `UITargetedPreview` via `clickPresentationInteraction:previewForHighlightingAtLocation:` (`0x186ab0820`). `_UIContextMenuPresentationAnimation` contains a `UIViewFloatAnimatableProperty *animationProgress` at offset `0x40`; `-_prepareAnimatablePropertyBasedAnimations` (`0x186546578`) creates property transformers for reparenting, accessories, and background effects, and `-performTransition` (`0x186545a14`) starts its normal animation. **Static limit:** no verified edge connects force-driver progress to that presentation animation property. Pressure-continuous source highlighting is established; pressure-continuous *preview expansion* in modern menus is not.

The native preview-commit bridge is explicit. `UIContextMenuInteraction -_fulfilledConfigurationForConfiguration:atLocation:` (`0x186ab1444`) stores the app-provided preview controller (`0x186ab1834`) and creates a `UIAction` as `previewAction` (`0x186ab18bc–0x186ab18d0`) only for a single-item menu with `menuAppearance == 1` and either `willPerformPreviewAction` or private `willCommit` delegate support (the class-dump ivar flags at offsets `0x0a` and `0x1d`; branch `0x186ab183c–0x186ab1850`). The action handler (`0x186ab196c`) extracts its sender and calls `-_contextMenuPresentationPreviewWasTapped:` (`0x186ab19b4`). `_UIContextMenuUIController -_handlePlatterActionTapGesture:` (`0x18684b034`) checks that the menu is presented and the tap recognizer has reached state `3`, then calls that action's `performWithSender:target:` with its presentation delegate as sender (`0x18684b058–0x18684b0ac`). The tapped-preview method (`0x186ab2ab0`) creates `_UIContextMenuAnimator` from the configuration's preview controller, calls `-_delegate_tappedPreviewForConfiguration:withAnimator:`, then uses the native commit animation or cancellation path (`0x186ab2af4–0x186ab2cf0`). The delegate helper (`0x186ab38f4`) dispatches the public `contextMenuInteraction:willPerformPreviewActionForMenuWithConfiguration:animator:` when implemented.

The tapped-preview bridge itself does not require a generated `previewAction`. At
entry it checks the interaction's cached public `willPerformPreviewAction` flag at
offset `0x0a` and private `willCommit` flag at offset `0x1d`, returning only when
both are false (`0x186ab2ae0–0x186ab2af0`). It then obtains the presentation's
preview controller, creates `_UIContextMenuAnimator`, invokes the matching delegate
callback, and follows UIKit's normal commit or cancellation transition. Alpha38
therefore accepts a bridge-only Pop route when a presented configuration has a real
preview controller and its interaction delegate implements either
`contextMenuInteraction:willPerformPreviewActionForMenuWithConfiguration:animator:`
or `contextMenuInteraction:willCommitWithAnimator:`. Configurations with a native
`previewAction` continue to invoke that action, matching UIKit's platter-tap path.

The post-Peek handoff recognizer must not be treated as proof that action scrubbing
began. In 22H20, `_UIContextMenuActionScrubbingHandoffGestureRecognizer` can cross
its movement hysteresis and enter Began/Changed outside the menu. UIKit's
`_UIContextMenuUIController -_handleActionHandoffGesture:` starts scrubbing only
when the state is Began/Changed **and** the touch is inside `menuView.bounds`
(`0x18684b10c–0x18684b180`). Alpha41 mirrors that conjunction. Earlier alpha37–40
variants could cancel Pop merely from movement or from geometric overlap before
scrubbing actually began.

The retained legacy family is not evidence that current system UI uses it. The
22H20 cache still contains `UIPreviewInteractionController`,
`_UIPreviewInteractionClassicImpl`, `_UIViewControllerPreviewingContext`, and the
public `previewingContext:commitViewController:` route, but class inventories for
SpringBoard, Control Center, and Cover Sheet contain no verified legacy previewing
use. Third-party applications that still register a legacy preview context can use
UIKit's retained native physical-force state machine; modern system surfaces must
be handled through their actual context-menu or click-presentation delegates.

**Smallest diagnostic experiment, not a shipping hook:** In the diagnostic app, add a standard `UIContextMenuInteraction` whose delegate returns a preview controller and implements the public commit callback. Log the active force driver, `clickDriver:didUpdateHighlightProgress:`, presentation creation, `previewAction` presence, preview animation progress, and the public commit callback during light, first-threshold, and second-threshold presses. If the menu is visibly presented and the same physical touch crosses a distinct Pop threshold, invoke only its existing `previewAction` via `performWithSender:target:` with the current `_UIContextMenuPresentation` as sender and `nil` target, matching UIKit's tap path. Guard on nonnil action, current presentation, one commit per touch, and no cancellation/drag; perform from the next main-loop turn to avoid reentrancy in a touch callback. This should be tried only in the diagnostic app first. It would adapt modern native preview and commit behavior; it would not by itself restore original pressure-continuous Peek expansion.
