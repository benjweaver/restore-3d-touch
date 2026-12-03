# Release checklist

This checklist covers the iOS 13–18 capability-gated alpha. Only the iPhone XS Max
(`iPhone11,6`) on iOS 18.7 build `22H20` has physical evidence.

## Pre-deployment

- [x] Run normal, AddressSanitizer, and UndefinedBehaviorSanitizer core tests.
- [x] Build the diagnostic app with source warnings treated as errors.
- [x] Build the 0.1.0 rootless package for arm64 and arm64e with iOS 15 minimum.
- [x] Keep the unbuilt rootful arm64/legacy-arm64e workflow available to
  contributors without making it a release requirement.
- [x] Validate Debian metadata, package paths, plists, binary slices, and removed
  Home animation symbols.
- [x] Keep Haptic Touch fallback and diagnostic logging off by default.
- [x] License the source as GPL-3.0-or-later with the project owner’s approval.
- [x] Keep package-repository hosting out of this release; distribute the `.deb`
  through the tagged GitHub release.
- [x] Supply the accepted alpha47 package as `ROLLBACK_PACKAGE` on the first
  scripted upgrade so it is retained as the last-known-good artifact.

## Device acceptance

- [x] Install the final 0.1.0 package, verify device-side hash
  `7f23e219d56997c69088326bc6b09ce77327390238fac2ce46b14bab061b0451`,
  restart SpringBoard, and confirm no new crash report appears.
- [ ] Confirm Settings loads the bundle and icon and live switches take effect.
- [x] Compare firm presses and long light holds in Home Screen, Safari, keyboard,
  Control Center, Lock Screen, and notification interfaces.
- [x] Confirm Safari Peek, pressure Pop, native Pop haptic, keyboard force trackpad,
  and ordinary typing. Messages, Photos, and per-app exclusions remain broader
  compatibility coverage rather than release blockers.
- [x] Capture recent crash reports; only the rejected pre-fix SpringBoard report
  exists after the accepted package's test pass.
- [ ] Measure activation latency, false activations, CPU/memory overhead, and idle
  impact against a tweak-disabled baseline.
- [x] Describe rootful behavior as unbuilt and untested; require contributors to
  record matching physical evidence before changing that status.

## Recovery and release gate

- [x] Verify `rollback.sh disable`, restore alpha47, and reinstall the candidate.
- [x] Verify uninstall leaves no package, tweak dylib, injection filter, or local
  archive, then reinstall the accepted build with its alpha47 rollback.
- [x] Have the project owner accept the physical behavior.
- [x] Commit the accepted build and push the private repository.
- [x] Obtain the project owner’s approval for a public repository and tagged release.

Stop and disable injection after a SpringBoard crash loop, input loss, repeated
false activation, or a package identity/hash mismatch. The tweak never modifies
system binaries.
