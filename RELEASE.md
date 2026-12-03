# Release checklist

This checklist applies to the guarded iPhone XS Max (`iPhone11,6`) iOS 18.7
build `22H20` alpha. It does not establish support for another device or build.

## Pre-deployment

- [x] Run normal, AddressSanitizer, and UndefinedBehaviorSanitizer core tests.
- [x] Build the diagnostic app with source warnings treated as errors.
- [x] Build the rootless package for arm64 and arm64e.
- [x] Validate Debian metadata, package paths, plists, binary slices, and removed
  Home animation symbols.
- [x] Keep Haptic Touch fallback and diagnostic logging off by default.
- [ ] Choose the source license with the project owner.
- [ ] Add a package-repository icon URL after the public destination is chosen.
- [ ] Supply the accepted alpha45 package as `ROLLBACK_PACKAGE` on the first
  scripted upgrade so it is retained as the last-known-good artifact.

## Device acceptance

- [ ] Install the exact validated package and verify its device-side hash.
- [ ] Confirm Settings loads the bundle and icon and live switches take effect.
- [ ] Compare firm presses and long light holds in Home Screen, Safari, Messages,
  Photos, keyboard, Control Center, Lock Screen, and notification interfaces.
- [ ] Confirm Peek dismissal, pressure Pop, native Pop haptic, scroll/drag
  cancellation, ordinary typing, and per-app exclusions.
- [ ] Capture recent SpringBoard, Preferences, and diagnostic crash reports.
- [ ] Measure activation latency, false activations, CPU/memory overhead, and idle
  impact against a tweak-disabled baseline.

## Recovery and release gate

- [ ] Verify `rollback.sh disable`, then restore the candidate.
- [ ] Verify uninstall leaves no tweak dylib or injection filter, then reinstall.
- [ ] Have the project owner accept the physical behavior.
- [ ] Add the chosen license, commit the accepted build, and push the private repo.
- [ ] Publish or tag only after the project owner separately approves the public
  destination and release.

Stop and disable injection after a SpringBoard crash loop, input loss, repeated
false activation, or a package identity/hash mismatch. The tweak never modifies
system binaries.
