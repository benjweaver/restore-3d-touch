# Independent code review

Review scope: `Core/PressureRecognizer.*`, `Diagnostic/Sources/*`, diagnostic build configuration, and tests as of 2026-11-30. Source inspection only; no physical-device claims.

The five initial diagnostic findings below were addressed in later builds: the sample rate uses the measured window, cancellation has its own event, the menu label says presentation start, readout work runs once per delivered event, and the content is inside a scroll view. They remain here as the original review record.

## Alpha6 tweak review, 2026-12-01

An independent source review found no new high-priority issue in `Tweak/Tweak.xm` after the foreground refresh and original-driver restoration changes. The 22H20 `_UIClickPresentationInteraction -overrideDrivers` getter at `0x1857c6f58` returns its retained ivar directly, so the pointer-identity check can detect when UIKit or an app replaces the tweak's override. The enabled override still bypasses UIKit's later default-driver recomputation; apps that dynamically change their context-menu drivers need physical testing. This is static and source-review evidence, not a Safari or third-party app pass.

## Actionable findings

1. **P2 — Sampling frequency readout is wrong for the first second of a touch.** `PressureViewController.m:62-68` counts samples whose age is at most one second and displays that count as `Samples/s` at `:192`. A touch that has lasted 0.1 seconds with ten samples is displayed as 10 samples/s, although the observed rate is about 100 samples/s. Either compute rate from the actual interval between oldest and newest counted samples, or label it as a trailing-one-second sample count and defer a rate display until a full window exists. This matters because sampling frequency is a hardware-validation deliverable.

2. **P2 — Touch lifecycle and cancellation are invisible and cancellation is reported as an end.** `PressureViewController.m:81-104` does receive begin, move, end, and cancellation callbacks, but only force values are rendered; `touchesCancelled:` forwards to `touchesEnded:`. The diagnostic cannot distinguish a normal release from UIKit cancellation, which is especially relevant when the context menu recognizer attached at `:174` wins. Add a concise lifecycle status or event counter and give cancellation its own path. The goal explicitly calls for touch lifecycle events and gesture cancellation evidence.

3. **P2 — The context-menu label overstates what its callback measures.** `PressureViewController.m:228-238` calculates elapsed time in `willDisplayMenuForConfiguration` and labels it “Native menu displayed after.” That callback runs before display animation completes, so it measures UIKit's decision to begin presentation, not time until visible. Label it as activation/presentation-start latency, or record animator completion for visible-menu latency. The clock subtraction itself is valid: [Apple documents `UITouch.timestamp` as seconds since system startup using the `systemUptime` time base](https://developer.apple.com/documentation/uikit/uitouch/timestamp).

4. **P3 — The sample loop does more main-thread work than needed at high input rates.** `PressureViewController.m:62-69` scans up to 1,024 samples, formats and assigns a label, and requests redraw for every coalesced sample; `:72-78` can invoke that path many times per delivered event. Apple says [coalesced touches can arrive at up to 240 Hz](https://developer.apple.com/documentation/uikit/uievent/coalescedtouches%28for%3A%29). Store every sample, but update the label and graph once after each event (or at display cadence). This avoids the diagnostic itself perturbing the rate and latency it aims to measure.

5. **P3 — Large accessibility text can make the diagnostic unusable.** `PressureViewController.m:195-207` places all content in a vertical stack with a fixed minimum graph height and no scroll container. At large Dynamic Type sizes, the constraints may not fit the XS Max screen and can clip the graph or instructions. Put the stack in a scroll view while preserving the graph's usable touch area.

## Confirmed properties and limits

- The recognizer uses only a caller-supplied normalized force sample; no elapsed-time, contact-radius, or density substitute appears in `Core/PressureRecognizer.c:24-51`. Its thresholds are checked for finite, ordered values within `[0, 1]` at `:5-11`.
- The diagnostic reads `UITouch.force` and `maximumPossibleForce` directly at `PressureViewController.m:52-60`, consistent with [Apple's force-tracking documentation](https://developer.apple.com/documentation/uikit/tracking-the-force-of-3d-touch-events). It has no raw HID measurement. The label at `:182` says so, and its UI must not be interpreted as proving raw digitizer delivery or system-process behavior.
- The `PressureRecognizer` tests exercise nominal thresholds, light updates, release, cancel, and invalid normalized values (`Tests/PressureRecognizerTests.c`). They do not establish UIKit integration or physical force delivery.
- `UIEvent.coalescedTouchesForTouch:` returns chronological samples including a copy of the main touch, according to [Apple's documentation](https://developer.apple.com/documentation/uikit/uievent/coalescedtouches%28for%3A%29). The loop at `PressureViewController.m:72-78` is therefore sound; the timestamp filter at `:54-57` drops duplicate timestamps.
