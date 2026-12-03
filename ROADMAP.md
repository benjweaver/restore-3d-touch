# Roadmap

## Current release candidate

The alpha45 baseline is usable on the primary XS Max, and the custom Home Screen animation experiment has been removed. Alpha47 is the release-candidate hardening build. The next work is to install it, verify recovery, and run the remaining acceptance checks before calling it a release.

1. Finish package metadata, Settings icon, package validation, and rollback verification.
2. Complete physical checks for keyboard, UIKit previews and commits, Home Screen gesture conflicts, Control Center, Lock Screen, and notifications.
3. Measure latency, false activations, CPU/memory overhead, and idle impact against a tweak-disabled baseline.
4. Settle the source license with the project owner; prepare release notes and a tagged package only after acceptance.

## After the primary target

1. Investigate iOS 17, then iOS 16 and 15, using each release’s framework binaries and a matching jailbreak test environment.
2. Add a compatibility adapter only when runtime or binary evidence shows a real class, selector, or behavior difference.
3. Test additional pressure-capable devices and arm64/arm64e package behavior.
4. Revisit remaining system and app interactions only where a native pressure path and a reliable commit route exist.
