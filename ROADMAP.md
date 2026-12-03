# Roadmap

## Current release candidate

Alpha48 replaces the single-build gate with per-device, per-OS, and per-feature capability checks. The rootless package is the release artifact. Rootful support remains an unbuilt contributor path because it requires Xcode 11.7 and matching legacy hardware.

1. Complete alpha48 interaction acceptance and recovery checks on the primary device.
2. Publish the validated rootless package after the owner chooses the license and release destination.
3. Accept a contributor-built `iphoneos-arm` package only with Xcode 11.7 build evidence and physical testing on its claimed rootful targets.
4. Measure latency and overhead, settle the owner-controlled license, and release only after acceptance.

## After the primary target

1. Acquire representative iOS 13–17 caches and record private selector differences.
2. Add a compatibility adapter only when runtime or binary evidence shows a real class, selector, or behavior difference.
3. Test additional pressure-capable devices and arm64/arm64e package behavior.
4. Revisit remaining system and app interactions only where a native pressure path and a reliable commit route exist.
