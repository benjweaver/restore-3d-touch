# Architecture

## Current implementation

- `Diagnostic/` is a native UIKit app. It displays event-delivered `UITouch.force`, `maximumPossibleForce`, touch lifecycle, and a short in-memory graph. It also contains isolated modern-menu and legacy-preview probes. It does not estimate pressure from duration or contact area.
- `Core/Preferences.h` names the preference domain, change notification, and every key, so the tweak and the Settings bundle cannot drift apart. The Settings plists repeat the key names and must match it.
- `Core/InteractionPolicy` is shared by the production tweak, Settings pressure test, and host tests. It provides Apple's historical Light, Medium, and Firm multipliers, normalizes the guarded Pop fallback, and centralizes OS-specific system activation styles. UIKit's retained `_UIForceLevelClassifier` and `_UIPreviewInteractionStateRecognizer` consume the multipliers through their native sensitivity paths. Force scaling is limited to the modern `_UIForceClickInteractionDriver`, whose verified iOS 18.7 handler uses fixed thresholds and does not read Apple's sensitivity setting.
- `Tweak/Tweak.xm` installs guarded hooks for context menus, SpringBoard interactions, keyboard force gestures, Control Center, notifications, and prominent Lock Screen controls. It adds Apple’s physical-force driver or selects the retained force path only after checking the relevant runtime class and selector.
- `Core/DeviceEligibility` allowlists every 3D Touch product identifier and its actual iOS ceiling: 6s/7 through iOS 15, 8/X through iOS 16, and XS/XS Max through iOS 18. UIKit must also report force capability available.
- Each feature group checks its own runtime classes and selectors before Logos installs it. A missing keyboard, context-menu, Control Center, notification, or Lock Screen path disables only that adapter and leaves stock behavior.
- Feature preferences currently default on, Haptic Touch fallback defaults off, and diagnostic logging defaults off. Settings posts a Darwin notification, and each injected process also rereads settings when it returns to the foreground; both run the same refresh. Sensitivity, haptics, and logging apply at once. Context-menu drivers are rebuilt only when a setting that selects them changes (the process's enable state, touch-and-hold fallback, Home Screen, or Control Center), and an in-progress touch keeps its Pop state. Some interaction objects may retain cached drivers until their app or SpringBoard is relaunched.
- `Preferences/` keeps the main page outcome-focused and moves feature kill switches and diagnostics to subordinate pages. Its exclusions controller reads visible apps directly from LaunchServices, so AppList and SpringBoard IPC are not dependencies. The custom iOS 12 Home Screen animation code was removed; Home Screen quick actions use native system presentation.
- `scripts/` builds and validates distinct rootless and rootful packages, and provides device deployment, crash listing, rollback, profiling, and tests. Credentials are supplied through the environment or SSH configuration, not stored in source.

## Boundaries

The tweak reuses native drivers and presentation paths where verified. The diagnostic’s classic preview probe demonstrates UIKit’s surviving pressure-responsive Peek and Pop implementation, but it does not prove every app has a compatible preview or commit path. A Pop bridge only commits previews that expose a verified native action or commit callback.

Only `iPhone11,6` on build `22H20` has physical evidence. Capability checks make wider installation conservative, but they do not prove private behavior on iOS 13–17 or another jailbreak injector.
