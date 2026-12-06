# Changelog

## Unreleased

## 0.1.5 - 2026-12-05

The first release under the package ID `dev.benjweaver.native3dtouch`. Earlier
test builds used `org.restore3dtouch.native` and were withdrawn. Installing
this package removes that one and carries its settings over.

### Added

- Reconnect real `UITouch.force` input to UIKit's retained force-press drivers,
  so a firm press works again on iPhones with 3D Touch hardware: Peek and Pop in
  Safari and in apps that use UIKit's previews, Home Screen quick actions, the
  keyboard trackpad, and the tested Control Center, Lock Screen, and
  notification controls. It never estimates pressure from touch duration or
  contact size.
- Run only on an allowlisted iPhone with pressure hardware, on an iOS version
  that model supports, where UIKit reports force capability; each feature also
  checks for the private classes and selectors it needs and leaves iOS alone
  without them.
- Settings with a switch to turn it off, Light, Medium, and Firm sensitivity,
  an optional touch-and-hold fallback (off by default), a switch for each
  feature, Excluded Apps through AltList's app picker, and a Test 3D Touch page
  with a landscape image to Peek and Pop and a live pressure meter.
- A rootless package for iOS 15 to 18, tested on an iPhone XS Max with iOS 18.7,
  Dopamine, and ElleKit. Other devices and iOS versions are experimental.
- Publish releases to the package repository at apt.benjweaver.dev with
  `scripts/publish-apt.sh`, and capture depiction screenshots from a device
  with `scripts/capture-screenshots.sh`.

### Known issue

- Rarely, dismissing a Pop on the Test 3D Touch page returns Settings to an
  unrelated page.
