# Release checklist

This checklist covers version 0.1.5, the first release under the package ID
`dev.benjweaver.native3dtouch`. Only the iPhone XS Max (`iPhone11,6`) on iOS
18.7 build `22H20` has physical evidence. The tweak and Settings source match
0.1.4 apart from the IDs; the package adds `Conflicts` and `Replaces` on the
old ID, `org.restore3dtouch.native`, and a `postinst` that carries settings
over from the old domain.

## Pre-deployment

- [x] Run the core tests.
- [x] Build the 0.1.5 rootless package for arm64 and arm64e with iOS 15 minimum.
- [x] Run `test-release.sh`: Debian metadata, package paths, plists, binary
  slices, icon sizes, and the deployment scripts against a stand-in device.
- [x] Keep Haptic Touch fallback and diagnostic logging off by default.
- [x] Describe rootful behavior as unbuilt and untested.

## Device acceptance

- [x] Install a 0.1.5 build with the new IDs; the owner reported it working.
- [x] Reinstall 0.1.4 with Sensitivity set to Firm, then install the final 0.1.5
  with apt: apt removed 0.1.4, the `postinst` carried the setting over, and the
  settings page showed Firm after a SpringBoard restart.
- [x] The final package installed with matching host/device SHA-256
  `387e485526d1d11d8127d2f2b7c5e6168f86b2a46ce70ccab90790b722a61046`; no new crash report.
- [x] Make 0.1.5 the device rollback package, verified on the device by the
  same SHA-256.
- [ ] Rarely, dismissing a Pop on the test page returns Settings to an unrelated
  page. Known issue; not a release blocker.
- [ ] Measure activation latency, false activations, CPU/memory overhead, and idle
  impact against a tweak-disabled baseline. This remains post-release profiling.

## Release gate

- [x] Obtain the project owner's approval for the 0.1.5 tagged release, and for
  withdrawing the 0.1.0 to 0.1.4 releases published under the old ID.

## Publishing

After the owner approves a release and the tagged GitHub
release with its rootless `.deb` exists:

- [ ] Run `./scripts/publish-apt.sh --dry-run vX.Y.Z` and check that it adds
  only the new `.deb` and the new changelog section.
- [ ] Run `./scripts/publish-apt.sh vX.Y.Z`. Its push to github.com/benjweaver/apt
  deploys apt.benjweaver.dev through Cloudflare Workers Builds.
- [ ] Confirm https://apt.benjweaver.dev/Packages lists the new version with the
  release `.deb`'s SHA-256, and that Sileo offers the update after a refresh.
- [ ] If what the tweak does, supports, or can't do changed, update
  `packages/dev.benjweaver.native3dtouch/package.json` in the apt repository and the
  project page on benjweaver.dev.

Stop and disable injection after a SpringBoard crash loop, input loss, repeated
false activation, or a package identity/hash mismatch. The tweak never modifies
system binaries.
