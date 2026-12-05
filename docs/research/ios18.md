# iOS 18.7 target binary investigation

Status: firmware identity and UIKitCore implementation inspected; live UIKit force delivery and native force driver attachment observed on the primary device. Precise activation timing, raw HID mapping, and broad system compatibility remain unmeasured.

## Physical XS Max findings, 2026-11-30

`ideviceinfo` identifies the test device as `iPhone11,6` / D331pAP, iOS 18.7 build 22H20. Dopamine's rootless bootstrap, ElleKit 1.2, Sileo 2.5.1, and PreferenceLoader 2.3.3 are installed. The diagnostic app's trait collection reports force capability 2 (available). During real finger input, `UITouch.force` changes and `maximumPossibleForce` is 6.6667. The graph has shown event rates around 90–96 samples/s. This is live UIKit force delivery on the primary device; it is not a raw HID measurement or a calibrated pressure curve.

In the diagnostic's stock mode with the tweak enabled, `_UIClickPresentationInteraction allDrivers` reports `_UIForceClickInteractionDriver`, `_UIPressClickInteractionDriver`, and `_UISecondaryClickClickInteractionDriver`. It does not list `_UILongPressTimeoutClickInteractionDriver` while Haptic Touch fallback is off. A native menu was observed with the force driver active and a high force spike in the graph. The existing aggregate records are too long and moved too far to establish a clean activation threshold or quick-press latency. The diagnostic app's manual installation is denied a Documents write by its sandbox; per-touch aggregate records are now sent to the local device log for measurement. No raw touch positions are logged.

The first alpha rootless package installed successfully with `dpkg`; the second alpha adds an `SBIconView` guard. With the second alpha and Haptic Touch fallback off, the owner observed a Safari Home Screen quick actions menu from a firm press, while a long light hold did not open it. The [device screenshot](../evidence/home-force-menu.png) shows the native Safari quick actions menu. SpringBoard remained running and wrote no new crash report. This is one tested icon and gesture pair, not a broad app or OS compatibility claim. A later isolated diagnostic verified original Peek and Pop; its live trace is in [legacy Peek and Pop notes](legacy-peek-pop.md).

## Verified target firmware

The installed `ipsw` 3.1.749 tool queried its local AppleDB checkout for iOS 18.7 build `22H20` and returned the Apple CDN restore image for `iPhone11,2`, `iPhone11,4`, and `iPhone11,6` (8,848,366,819 bytes, SHA-256 `7c562dd32435b065d96d2f6e394f2ad1644f865ca9ec5152e749e4e3a957e46f`). The [Apple CDN IPSW](https://updates.cdn-apple.com/2025FallFCS/fullrestores/082-75719/D271E370-84A4-494D-8547-BDBE20AC1EEA/iPhone11,2,iPhone11,4,iPhone11,6_18.7_22H20_Restore.ipsw) manifest was read directly with `ipsw info --remote`. It identifies the iPhone XS Max variants `iPhone11,4_D331AP_22H20` and `iPhone11,6_D331PAP_22H20`, both A12 (`t8020`). Confidence: high for the public firmware.

The primary agent subsequently verified the connected physical device over USB as `iPhone11,6`, board `D331pAP`, iOS 18.7 build `22H20`, arm64e. The public restore image is therefore an exact model/build match for the primary device. USB verification establishes identity only; runtime force and injection behavior remain untested.

The remote ZIP listing identifies `043-60337-022.dmg.aea` as SystemOS (1.7 GB), `043-60407-022.dmg.aea` as the file system (6.7 GB), `kernelcache.release.iphone11` (19 MB), and `Firmware/D331p_Multitouch.im4p` (2.5 MB). These are ZIP member identities only, not proof of the contents of UIKitCore, SpringBoard, or the digitizer firmware. Confidence: high.

The D331p multitouch ZIP member was extracted to `research/firmware/ios18/22H20__iPhone11,2_4_6/Firmware/D331p_Multitouch.im4p`. `ipsw img4 im4p info` identifies an `mtfw` payload, version `1`, 2,506,309 data bytes. This establishes the relevant firmware artifact and format, but does not establish that UIKit receives pressure events. Confidence: high for the artifact metadata.

`ipsw img4 im4p extract` produced `research/firmware/ios18/D331p_Multitouch.bin`. Its embedded configuration begins with an XML-like `<dict>` and, under `<key>MultitouchProperties</key><dict>`, contains these exact fields:

| Field | Embedded value | Confidence |
| --- | --- | --- |
| `ForceSupported` | `<true/>` | High: directly read from target firmware payload |
| `MinDigitizerPressureValue` | `0x0` (resolved `IDREF="20"`) | High |
| `AccurateMaxDigitizerPressureValue` | `0x190` (400) | High |
| `ExtendedMaxDigitizerPressureValue` | `0x190` (resolved `IDREF="423"`) | High |

The same embedded configuration names a `3DTouch` report group and a `luna-force-calibration` property. These are evidence that force-related firmware configuration persists for D331p in 22H20. They do **not** prove that a live device sends changing values, that BackBoard or UIKit preserves them, or that the firmware's pressure units map directly to `UITouch.force` or a useful threshold. Keep threshold selection pending physical measurement.

The local IPSW's `D331_Multitouch.im4p` (for the other XS Max board variant) was extracted and unwrapped in the same way. Its 2,506,309-byte payload has the same SHA-256 (`4c3db8eabac3de23365bc4809fb6ee556f29f849ef99bfd622bedd98a767e58a`) as the D331p payload. Thus the force configuration above is identical in both XS Max multitouch firmware payloads in this IPSW. Confidence: high for byte identity; still no live event finding.

## Local constraints and remaining checks

No matching local iOS 18.7 dyld cache or UIKitCore binary was found in the workspace or searched development paths. The primary agent is obtaining the arm64e cache; this investigation will use that copy rather than download it twice.

`Revoke` currently lists `com.openai.codex` and `com.openai.codex.cli` under Local Network blocked. No local-network device connection was attempted. A sandboxed remote `ipsw info` failed DNS resolution; the same read-only command succeeded with sandbox escalation. `xcrun devicectl list devices` timed out initializing CoreDeviceService, so it provided no evidence of an attached device.

The installed `ipsw` is 3.1.749, which rejects `extract --ranged`. Extracting a single SpringBoard binary from the remote encrypted file system is therefore unavailable through this version; no full file system image was downloaded. A device copy or a newer `ipsw` with ranged extraction can supply it.

Once the cache is present, inspect `UIKitCore` and related target images using exact install paths and record class-dump output, signatures, and implementation addresses for force, context menu, and preview selectors. Then compare these static findings to live 22H20 runtime observations. The exact on-device build should be read before treating the public image as a match.

## Candidate questions, not findings

1. Does `UITouch` continue receiving nonconstant physical `force` updates during stationary touches on iPhone XS Max 22H20?
2. Which target UIKitCore recognizer, if any, still has a force-driven activation path?
3. Does SpringBoardHome use a separate recognizer or shared UIKitCore context menu machinery?
4. At which input layer, if any, is physical pressure suppressed or transformed?

The questions above require physical-event and process instrumentation even after the static class and method findings below.

## UIKitCore arm64e static findings

The exact 22H20 arm64e dyld cache was extracted from the public IPSW at `firmware/extracted/22H20__iPhone11,6/dyld_shared_cache_arm64e` (with adjacent subcaches). The `UIKitCore` image has install name `/System/Library/PrivateFrameworks/UIKitCore.framework/UIKitCore`. `ipsw dyld extract --slide --objc --stubs` produced `research/firmware/ios18/extracted/UIKitCore`, SHA-256 `ef15d9cf96fe88763d9c31a8f7666ed00b8fdf191b0b2c8d8153d40f9bb7e41b`. Addresses below are unslid cache virtual addresses, verified by `ipsw class-dump --re -V` and `ipsw dyld disass`. The extracted Mach-O was also opened in REA with Ghidra 12.1.4 for a focused cross-check; analysis is pending.

| Image/class | Verified methods or state | Meaning and limit |
| --- | --- | --- |
| `UITouch` | `force` at `0x1854d035c`, `maximumPossibleForce` at `0x1854cee68`, `_pressure` at `0x1858454bc`; ivars `_pressure`, `_maximumPossiblePressure`, `_forceStage`, `_hidEvent` | Pressure storage and public force getters persist. `_pressure` loads a stored double from offset `0xd8`; no live value has been measured. |
| `UITouchForceGestureRecognizer` | `minimumRequiredTouchForce`, `automaticTouchForce`, `allowableMovement`; `_evaluateTouches:withEvent:` at `0x18622e0f4`, `_evaluateWithTouchForce:centroidAtLocation:` at `0x18622e2b8`, `_validateHysteresis` at `0x18622e580` | A force recognizer persists with threshold, movement, touch-count, and gesture-state handling. `_evaluateTouches:` calls `force` on each `UITouch` and averages it. |
| `_UIForceClickInteractionDriver` | `+requiresForceCapability` at `0x186a11abc`, `-init` at `0x186a11864`, `gestureRecognizer` (typed `UITouchForceGestureRecognizer`), `touchForce` | `+requiresForceCapability` returns true. `-init` constructs the force recognizer, sets one-touch maximum and `automaticTouchForce` to zero, then keeps normal view touches uncancelled. This driver is not a duration-generated force path. |
| `UIContextMenuInteraction` | `_presentationInteraction` typed `_UIClickPresentationInteraction`, `reachedForceThreshold`, `-activationStyleForClickPresentationInteraction:` at `0x18563b908`, `-setDrivers:` at `0x18563b380` | Modern context menus still have a native force-driver interface. Static analysis does not show whether apps normally select it. |
| `_UIClickPresentationInteraction` | `overrideDrivers`, `allDrivers`, `reachedForceThreshold`, `-setOverrideDrivers:` at `0x18563b2b0`, `-_refreshAllDrivers` at `0x18555f130` | `-setOverrideDrivers:` updates the list and refreshes drivers; `-_refreshAllDrivers` sets each driver's view, delegate, and allowable movement. |

`__UIClickInteractionDefaultDrivers` at `0x18555e3e8` selects a primary driver by activation style, then also includes `_UIPressClickInteractionDriver` and `_UISecondaryClickClickInteractionDriver`. The selection table at `0x1e7332b10` contains, in style order 1–4, `_UICompatibilityForceClickInteractionDriver`, `_UIControlCenterClickInteractionDriver`, `_UICoversheetClickInteractionDriver`, and `_UIForceClickInteractionDriver`; the fallback at `0x1e7307ff8` is `_UILongPressTimeoutClickInteractionDriver`. The table entries were read from the extracted Mach-O's `__DATA_CONST` and identified with `ipsw dyld a2s`. `UIContextMenuInteraction -activationStyleForClickPresentationInteraction:` returns style 1 only when its delegate implements `_activationMethodForContextMenuInteraction:` and returns 1; otherwise it returns 0. The usual delegate behavior on the physical device remains unmeasured.

The force recognizer's `_evaluateAutomaticTouchForceForTimeInterval:actualTouchForce:` at `0x18622e748` returns actual force when its configured `automaticTouchForce` is zero, as set by `_UIForceClickInteractionDriver -init`. `_evaluateWithTouchForce:` compares against `minimumRequiredTouchForce` while the recognizer is possible, sets state `Began` on crossing, and updates touch force through its active state. `_validateHysteresis` rejects excess movement or too many touches. These are disassembly-level findings, not a completed runtime gesture test.

### Candidate native integration, pending runtime validation

`UIContextMenuInteraction -setDrivers:` forwards an array of driver **instances** to `_UIClickPresentationInteraction -setOverrideDrivers:`. A narrow compatibility hook could use this after a context menu interaction attaches to its view, supplying `_UIForceClickInteractionDriver` and optionally the stock long-press driver. This would let the existing menu presentation, actions, animation, gesture relationships, and feedback machinery run. Before implementing it, check on-device `UITouch.force` variability and whether `_UIForceClickInteractionDriver` receives events and reaches `Began`; then test stock fallback and cancellation. This is a candidate, not a working tweak.

`_UIForceClickInteractionDriver -setView:` at `0x186a11b58` removes its recognizer from the old view and calls `addGestureRecognizer:` on the new view; it does not require a separate global touch interceptor. `-cancelInteraction` toggles its recognizer disabled and enabled to reset it. Driver construction and attachment are therefore self-contained in the surviving UIKitCore code. Actual relationship to app scroll/drag recognizers still needs hardware testing.

`_UIForceClickInteractionDriver -_handleGestureRecognizer:` at `0x186a11d94` reads `touchForce` and recognizer state, asks the presentation interaction delegate `clickDriver:shouldBegin:`, feeds its native state machine, and, while active, calls `clickDriver:didUpdateHighlightProgress:` with force scaled by a constant. This is direct static evidence for continuous pressure-responsive modern context-menu highlighting. The constant's behavioral units, animation smoothness, and force values on the target phone are unmeasured.

### Legacy Peek and Pop path

`UIPreviewInteraction`, `_UIPreviewInteractionClassicImpl`, `_UIPreviewInteractionGestureRecognizerTouchForceProvider`, `_UIPreviewInteractionStateRecognizer`, `_UIDeepPressAnalyzer`, and `_UIPreviewPresentationController` remain in target UIKitCore. `-[UIPreviewInteraction initWithView:]` at `0x1865a6ba8` selects classic or click-based implementations using `__UIInternalPreference_UseClickBasedPreviewInteraction`; the runtime/default value was later observed as classic for the diagnostic registration. The classic implementation's `-_updateForContinuousEvaluation:` at `0x1865aafd0` reads its provider's `touchForce` and calls `-_updateInteractionStateRecognizerForTouchForce:atTimestamp:withCentroidAtLocation:`. Its `-_updateFeedbackTowardNextState:progress:` at `0x1865ab8c8` targets `__UIStatesFeedbackGeneratorForcePresentationStatePreview`; `-_updateHighlighter:` at `0x1865abbbc` passes a `fractionComplete` to the highlighter. It has `_presentPreviewViewControllerIfNeeded` and reset/dismiss methods. Later physical testing confirmed this path in the isolated diagnostic, as detailed in [legacy Peek and Pop notes](legacy-peek-pop.md). The classic path creates a `CADisplayLink` for continuous evaluation, which may have performance implications if reactivated broadly.

Modern `UIContextMenuInteraction` still exposes delegate preview methods and `-_delegate_performPreviewActionCommitAnimation:`; `_UIClickPresentationInteraction` has `-_performPreviewPresentation`, `-clickDriver:didUpdateHighlightProgress:`, and `-_driverClickedDown`/`-_driverClickedUp`. These are plausible native continuation points for pressure-based Peek/Pop, but their behavior and app support need live instrumentation before any implementation claim.

### SpringBoardHome relationship

The 22H20 `SpringBoardHome` image includes `SBIconView` with a `UIContextMenuInteraction *_contextMenuInteraction` ivar and a readonly `contextMenuInteraction` property. It implements `UIContextMenuInteractionDelegate`, including `-contextMenuInteraction:configurationForMenuAtLocation:`, highlight/dismiss previews, and `-contextMenuInteraction:willPerformPreviewActionForMenuWithConfiguration:animator:`. Its separate `editingModeGestureRecognizer` is a `UILongPressGestureRecognizer`. This statically links Home Screen icon quick actions to the same UIKit context-menu mechanism while preserving a distinct editing gesture; it does not establish how an injected force recognizer will compete with editing or drag gestures on hardware.
