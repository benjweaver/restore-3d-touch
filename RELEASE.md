# Release checklist

This checklist covers version 0.1.2. Only the iPhone XS Max (`iPhone11,6`) on
iOS 18.7 build `22H20` has physical evidence.

## Pre-deployment

- [x] Run normal, AddressSanitizer, and UndefinedBehaviorSanitizer core tests.
- [x] Run the deployment, rollback, mark-known-good, and verification scripts end
  to end against a stand-in device, including a failed install, a corrupted
  upload, and a replaced build that must not become last-known-good.
- [x] Build the diagnostic app with source warnings treated as errors.
- [x] Build the 0.1.2 rootless package for arm64 and arm64e with iOS 15 minimum.
- [x] Keep the unbuilt rootful arm64/legacy-arm64e workflow available to
  contributors without making it a release requirement.
- [x] Validate Debian metadata, package paths, plists, binary slices, native
  sensitivity hooks, and removed Home animation symbols.
- [x] Keep Haptic Touch fallback and diagnostic logging off by default.
- [x] Distribute the `.deb` through the tagged GitHub release; no package
  repository is configured.
- [x] Keep the physically accepted 0.1.0 package as the device's
  last-known-good rollback artifact until the owner accepts 0.1.2, then make
  0.1.2 the rollback package with `mark-known-good.sh`.
- [x] Audit the release archive; it contains only the tweak, its filter, the
  Settings bundle, and the PreferenceLoader entry.

## Device acceptance

- [x] Install a `0.1.2~test1` build of the same source, restart SpringBoard, and
  confirm SpringBoard stays up with no new crash report.
- [x] Have the project owner try the build on the device and report it working.
- [x] Install the final 0.1.2 package and verify matching host/device SHA-256
  `334ef726b04238c235bca0d95def72ddcf86da53d9deae8b1f71adfc488e7b9e`.
- [ ] Re-run disable, rollback, and uninstall on the device. 0.1.2 changes when a
  build becomes last-known-good; the scripts are covered by stand-in tests, and
  the physical recovery pass from 0.1.1 still stands.
- [ ] Measure activation latency, false activations, CPU/memory overhead, and idle
  impact against a tweak-disabled baseline. This remains post-release profiling.
- [x] Describe rootful behavior as unbuilt and untested.

## Release gate

- [x] Obtain the project owner's approval for the 0.1.2 tagged release.

Stop and disable injection after a SpringBoard crash loop, input loss, repeated
false activation, or a package identity/hash mismatch. The tweak never modifies
system binaries.
