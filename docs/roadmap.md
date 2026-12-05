# Roadmap

## Current release

Version 0.1.4 adds a Test 3D Touch page, modeled on iOS 12's, where each
sensitivity can be felt with Peek and Pop on a sample image. It moves Excluded
Apps to AltList's app picker and redraws the Settings icon. It builds on 0.1.2's
settings refresh and verified-only rollback packages, and on 0.1.1's native
Light, Medium, and Firm sensitivity pipeline. Rootful support remains an unbuilt contributor
path because it requires Xcode 11.7 and matching legacy hardware.

1. Expand physical coverage to additional applications and genuine 3D Touch devices.
2. Measure activation latency, false activations, and idle overhead against a tweak-disabled baseline.
3. Accept a contributor-built `iphoneos-arm` package only with Xcode 11.7 build evidence and physical testing on its claimed rootful targets.

## After the primary target

1. Acquire representative iOS 13–17 caches and record private selector differences.
2. Add a compatibility adapter only when runtime or binary evidence shows a real class, selector, or behavior difference.
3. Test additional pressure-capable devices and arm64/arm64e package behavior.
4. Revisit remaining system and app interactions only where a native pressure path and a reliable commit route exist.
