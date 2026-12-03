# Roadmap

## Current release candidate

Version 0.1.0 replaces the single-build gate with per-device, per-OS, and per-feature capability checks. The rootless package is the release artifact. Rootful support remains an unbuilt contributor path because it requires Xcode 11.7 and matching legacy hardware.

1. Expand physical coverage to additional applications and genuine 3D Touch devices.
2. Measure activation latency, false activations, and idle overhead against a tweak-disabled baseline.
3. Accept a contributor-built `iphoneos-arm` package only with Xcode 11.7 build evidence and physical testing on its claimed rootful targets.
4. Measure latency and overhead, settle the owner-controlled license, and release only after acceptance.

## After the primary target

1. Acquire representative iOS 13–17 caches and record private selector differences.
2. Add a compatibility adapter only when runtime or binary evidence shows a real class, selector, or behavior difference.
3. Test additional pressure-capable devices and arm64/arm64e package behavior.
4. Revisit remaining system and app interactions only where a native pressure path and a reliable commit route exist.
