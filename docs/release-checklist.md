# Release checklist

This checklist covers version 0.1.4. Only the iPhone XS Max (`iPhone11,6`) on
iOS 18.7 build `22H20` has physical evidence. Since 0.1.2, only the Settings
bundle changed; the tweak and core code are identical.

## Pre-deployment

- [x] Run normal, AddressSanitizer, and UndefinedBehaviorSanitizer core tests.
- [x] Run the deployment, rollback, mark-known-good, and verification scripts end
  to end against a stand-in device.
- [x] Build the diagnostic app with source warnings treated as errors.
- [x] Build the 0.1.4 rootless package for arm64 and arm64e with iOS 15 minimum.
- [x] Validate Debian metadata, including the AltList dependency, package paths,
  plists, binary slices, icon sizes, and native sensitivity hooks.
- [x] Keep Haptic Touch fallback and diagnostic logging off by default.
- [x] Distribute the `.deb` through the tagged GitHub release.
- [x] Add 0.1.4 to apt.benjweaver.dev. It went there by hand, before
  `scripts/publish-apt.sh` existed.
- [x] Audit the release archive; it contains only the tweak, its filter, the
  Settings bundle, and the PreferenceLoader entry.

## Device acceptance

- [x] Install AltList 1.0.11 and test builds of the same source; the owner used
  the Excluded Apps picker, the new icon, and the Test 3D Touch page.
- [x] Confirm Pop on the test image commits at UIKit's stage 3 (tweak log).
- [x] Install the final 0.1.4 package and verify matching host/device SHA-256
  `45f21d888b31fa8807be8676d2dcb477701cc331e6e2a189e1ac5d328847fe97`; no new
  crash report.
- [ ] Rarely, dismissing a Pop on the test page returns Settings to an unrelated
  page. Known issue; not a release blocker.
- [x] After the owner accepted it, make 0.1.4 the device rollback package with
  `mark-known-good.sh`, verified on the device by the same SHA-256.
- [ ] Measure activation latency, false activations, CPU/memory overhead, and idle
  impact against a tweak-disabled baseline. This remains post-release profiling.
- [x] Describe rootful behavior as unbuilt and untested.

## Release gate

- [x] Obtain the project owner's approval for the 0.1.4 tagged release.

## Publishing

From the next release on, after the owner approves it and the tagged GitHub
release with its rootless `.deb` exists:

- [ ] Run `./scripts/publish-apt.sh --dry-run vX.Y.Z` and check that it adds
  only the new `.deb` and the new changelog section.
- [ ] Run `./scripts/publish-apt.sh vX.Y.Z`. Its push to github.com/benjweaver/apt
  deploys apt.benjweaver.dev through Cloudflare Workers Builds.
- [ ] Confirm https://apt.benjweaver.dev/Packages lists the new version with the
  release `.deb`'s SHA-256, and that Sileo offers the update after a refresh.
- [ ] If what the tweak does, supports, or can't do changed, update
  `packages/org.restore3dtouch.native/package.json` in the apt repository and the
  project page on benjweaver.dev.

Stop and disable injection after a SpringBoard crash loop, input loss, repeated
false activation, or a package identity/hash mismatch. The tweak never modifies
system binaries.
