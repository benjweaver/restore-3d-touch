# Architecture

## Current implementation

- `Diagnostic/` is a native UIKit app. It displays event-delivered `UITouch.force`, `maximumPossibleForce`, touch lifecycle, and a short in-memory graph. It also contains isolated modern-menu and legacy-preview probes. It does not estimate pressure from duration or contact area.
- `Core/PressureRecognizer` is an allocation-free, event-driven state machine for normalized force, with activation, Peek, Pop, release, cancellation, and reset. The current system hooks prefer Apple’s retained drivers; this shared recognizer is not the source of UIKit menu thresholds.
- `Tweak/Tweak.xm` installs guarded hooks for context menus, SpringBoard interactions, keyboard force gestures, Control Center, notifications, and prominent Lock Screen controls. It adds Apple’s physical-force driver or selects the retained force path only after checking the relevant runtime class and selector.
- The tweak is gated to `iPhone11,6` and build `22H20`. Injection is filtered to UIKit, SpringBoard, Safari, InputUI, and the diagnostic bundle. Other devices and builds keep stock behavior.
- Feature preferences currently default on, Haptic Touch fallback defaults off, and diagnostic logging defaults off. A Darwin notification refreshes settings in injected processes. Some interaction objects may retain cached drivers until their app or SpringBoard is relaunched.
- `Preferences/` supplies the PreferenceLoader bundle and per-feature switches. The custom iOS 12 Home Screen animation code was removed; Home Screen quick actions use native system presentation.
- `scripts/` provides local build, device deployment, crash listing, rollback, and core-test commands. Credentials are supplied through the environment or SSH configuration, not stored in source.

## Boundaries

The tweak reuses native drivers and presentation paths where verified. The diagnostic’s classic preview probe demonstrates UIKit’s surviving pressure-responsive Peek and Pop implementation, but it does not prove every app has a compatible preview or commit path. A Pop bridge only commits previews that expose a verified native action or commit callback.

The compatibility gate is intentionally narrower than the project’s hardware/OS research targets. The shared C state machine and static research do not establish compatibility with iOS 15–17, other XS variants, or other jailbreak injectors.
