# Changelog

## Unreleased

## 0.1.0-alpha4 - 2026-12-01

- Preserve each UIKit context menu's existing click drivers when adding physical force activation, removing only the native timeout driver when fallback is off.

## 0.1.0-alpha3 - 2026-11-30

- Add an opt-in UIKit context menu scope, initially limited to Safari for device validation.
- Trace the surviving classic Peek and Pop path in the diagnostic app; confirm pressure-driven presentation and native continuous animation on the iPhone XS Max.

## 0.1.0-alpha2 - 2026-11-30

- Package a disabled-by-default rootless tweak and native Settings bundle for the iPhone XS Max on iOS 18.7.
- Route diagnostic context menus through UIKit's retained force click driver when enabled.
- Limit the experimental SpringBoard hook to icon views before Home Screen testing.
- Add SSH deployment, rollback, and crash-listing scripts.

## 0.1.0-alpha1 - 2026-11-30

- Acquired the iPhone XS Max iOS 18.7 public IPSW and began target binary research.
- Added a native iPhone pressure diagnostic app and event-driven shared pressure recognizer.
- Added automated recognizer tests and research, compatibility, and testing documentation.
