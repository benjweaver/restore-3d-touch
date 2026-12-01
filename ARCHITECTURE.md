# Architecture

## Current components

- `Diagnostic/`: native UIKit app that captures event-delivered `UITouch.force`, `maximumPossibleForce`, timestamps, and a five-second in-memory graph. It also hosts an isolated legacy previewing view. Diagnostic-only transition tracing found the physical-force provider active through Peek and Pop on the test phone. The app never substitutes touch duration or contact area for pressure.
- `Core/PressureRecognizer`: event-driven, allocation-free recognition of activation, Peek, Pop, release, cancellation, and reset from normalized physical force. It has no clock, polling loop, logging, or platform dependency. Its current thresholds are supplied by the caller; calibration is pending.
- `Tweak/`: a narrow Logos hook on `UIContextMenuInteraction -didMoveToView:`. On the exact primary model/build, it attaches Apple's existing `_UIForceClickInteractionDriver` to enabled interactions. The SpringBoard branch requires an `SBIconView`; the diagnostic branch is isolated to its bundle ID. All switches default off.
- `Preferences/`: a native PreferenceLoader bundle for the global, diagnostic, Home Screen, and Haptic Touch fallback switches. A process restart is currently needed for an already attached interaction to read changed settings.
- `scripts/`: repeatable build, SSH deployment, local diagnostic deployment, crash-listing, and package rollback commands. No device credentials are stored.

## Intended integration order

1. Measure the installed native force driver's activation timing and threshold from controlled physical touch records.
2. Validate Home Screen quick actions with the icon-only hook and fallback disabled.
3. Reconstruct original Peek and Pop pressure-driven preview and commit transitions from iOS 12 binaries, adapting surviving 22H20 native components where available.
4. Add keyboard, Lock Screen, Control Center, other apps, and older-OS adapters only after each integration is verified.

The device uses Dopamine rootless and ElleKit. The package is `iphoneos-arm64`; the primary XS Max build gate prevents this implementation from activating on other devices or OS builds. The shared C recognizer is not yet used by the UIKit hook because UIKit's own surviving force recognizer is preferred.
