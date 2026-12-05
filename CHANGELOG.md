# Changelog

## Unreleased

### Added

- Publish releases to the package repository at apt.benjweaver.dev with
  `scripts/publish-apt.sh`, which adds the release's `.deb` and the changelog
  to github.com/benjweaver/apt.

## 0.1.4 - 2026-12-05

Version 0.1.3 was never released; its changes ship here.

### Added

- Turn the pressure test into a Test 3D Touch page modeled on iOS 12's 3D Touch
  settings: a Light, Medium, and Firm control that applies at once, and an
  original landscape image to Peek with a light press and Pop with a harder
  one, alongside the live pressure meter. Pop shows the full image as an
  overlay on the page rather than presenting a new screen.

### Changed

- Use AltList's app picker for Excluded Apps instead of a custom list, and
  depend on `com.opa334.altlist`. Existing exclusions carry over because AltList
  stores the same list of bundle identifiers under the same key.
- Redraw the Settings icon in the style of iOS 18's dark icons: blue "3D" on a
  near-black tile. `Artwork/make-icon.swift` generates every size.

## 0.1.2 - 2026-12-05

### Fixed

- Apply settings through one refresh path, whether Settings posts its change
  notification or an app returns to the foreground. Rebuild context-menu drivers
  only when a setting that selects them changes, and keep an in-progress touch's
  Pop state instead of resetting it.
- Use one rule for where the chosen sensitivity applies, so the force-click
  driver, native classifiers, and preview recognizer always agree.
- Stop promoting the replaced build to last-known-good on every deployment. Only
  a package named by `ROLLBACK_PACKAGE`, or the installed build after the new
  `mark-known-good.sh`, becomes the rollback target.
- Show the pressure test as a plain Settings page that scrolls at large text
  sizes without taking touches from the pressure pad.
- Link the Settings bundle against the repository's stubs even when Theos is
  installed outside the repository.
- Fail core tests on compile errors in sanitized builds instead of reporting the
  sanitizers as unavailable.
- Run the Pressure Diagnostic's launch keyboard probe once, hide its status bar,
  and label the driver force it logs.

### Changed

- Run the deployment, rollback, and verification scripts end to end against a
  stand-in device in tests, instead of searching their source text.
- Use `grep` instead of ripgrep in package validation, and accept any supported
  control archive compression.
- Share preference keys between the tweak and Settings through
  `Core/Preferences.h`, and factor duplicated driver, recognizer, and system
  activation code in the tweak.
- Skip building keyboard trace messages when debug logging is off.
- Remove the unused `PressureRecognizer` state machine and its tests.

## 0.1.1 - 2026-12-04

### Added

- Add Light, Medium, and Firm sensitivity using Apple’s original 0.8, 1.0,
  and 1.2 sensitivity positions.
- Add a native Settings pressure-test area driven by live `UITouch.force`.
- Test the production interaction policy for sensitivity, normalized Pop, and
  version-gated system activation styles.

### Changed

- Route Light, Medium, and Firm through UIKit's retained native force classifier
  and preview-recognizer sensitivity paths. Keep compatibility scaling only for
  the modern force-click driver, which bypasses Apple's sensitivity multiplier;
  verify all three presets on the iPhone XS Max.
- Replace the development-oriented top-level settings with a smaller main page
  and separate Features and Advanced pages.
- Combine context-menu activation and Peek and Pop under “Menus and Previews,”
  rename Haptic Touch fallback to “Allow Touch and Hold,” and remove the
  Safari-only and uninstalled diagnostic-app controls.
- Filter hidden, prohibited, placeholder, removed, and web applications from
  exclusions without adding an AppList dependency.
- Normalize the emergency Pop fallback against `maximumPossibleForce` and route
  system driver styles through the OS compatibility policy.

### Fixed

- Keep diagnostic staging and the single rollback copy outside
  `/var/jb/Applications`, remove leftovers from older deployments, and document
  that the rootless diagnostic must not coexist with an Xcode-installed copy, so
  Dopamine does not reject duplicate diagnostic bundle IDs.
- Serialize and cap diagnostic log files to prevent concurrent append races and
  unbounded growth.
- Notify injected processes immediately after an application exclusion changes.
- Make the custom pressure-test page participate in PreferenceLoader’s controller
  hierarchy instead of crashing when Settings assigns its root controller.

## 0.1.0 - 2026-12-03

- Replace the single iPhone XS Max/iOS 18.7 build guard with an explicit genuine
  3D Touch device and OS matrix, UIKit force-capability checks, and independent
  class and selector gates for each feature so unavailable paths retain stock
  behavior.
- Add rootless iOS 15–18 and rootful iOS 13–18 package workflows, including
  package-layout, architecture, deployment-target, and binary-slice validation.
  The rootless package is the release artifact; the rootful legacy-arm64e path is
  retained for contributors and has not been built or physically tested.
- Add automated eligibility coverage for every supported product identifier,
  each device family’s OS ceiling, excluded devices, and unsupported releases.
- Describe the iPhone XS Max on iOS 18.7 as the only tested environment and mark
  all other device and OS combinations experimental until physical evidence is
  recorded.
- Keep UIKit trait lookup out of process initializers and evaluate force capability
  from live interaction views, preventing an early SpringBoard launch assertion.
- Make an explicitly supplied rollback package take precedence over the currently
  installed archive during same-version development replacements.

## 0.1.0-alpha47 - 2026-12-02

- Cache feature preferences, application exclusions, and bundle identity outside
  touch-sample paths; refresh the snapshot through existing Darwin and foreground
  notifications.
- Keep keyboard pressure-only mode pressure-only when a force interaction cannot
  be installed instead of restoring the stock duration recognizer.
- Use the package's actual rootless MobileSubstrate paths for disable and uninstall,
  and keep rollback packages in the device's normal mobile data directory.
- Require a validated last-known-good package for the first scripted upgrade and
  reject unsafe package-version characters before constructing the SSH command.
- Keep device-state verification independent of host-only plist tools after local
  package validation has already checked the installed filter syntax.

## 0.1.0-alpha46 - 2026-12-02

- Add original Settings artwork and identify Ben Weaver as package author and
  maintainer.
- Validate package metadata, rootless paths, plists, arm64 and arm64e slices, and
  removed animation symbols before deployment.
- Expand pressure-recognizer coverage with exact boundaries, invalid values,
  deterministic sequences, and AddressSanitizer/UndefinedBehaviorSanitizer runs.
- Verify package identity and hash on both sides of SSH deployment, retain the
  current and last-known-good packages, and add explicit disable, reinstall,
  uninstall, and device-state checks.
- Bring release, compatibility, architecture, testing, and recovery documents in
  line with the guarded alpha45 behavior and its remaining physical test gaps.

## 0.1.0-alpha45 - 2026-12-02

- Delete the custom iOS 12 Home Screen animation feature, including its display
  link, backdrop filters, portal view, SpringBoard animation hooks, cached state,
  QuartzCore dependency, and Settings switch. Home Screen quick actions continue
  to use the lightweight native hardware-force driver path that worked before the
  animation experiment.

## 0.1.0-alpha44 - 2026-12-02

- Observe the Darwin preference notification in every injected process, refresh
  tracked context-menu drivers on the main thread, and update the live Pop kill
  switch without requiring an application foreground transition.
- Release presentation-scoped recognizer, timing, and haptic state when the
  post-Peek touch ends or is cancelled so a later touch cannot inherit elapsed
  Pop time.

## 0.1.0-alpha43 - 2026-12-02

- Restore Apple’s retained `_UIForceClickInteractionDriver` for
  `CSProminentButtonControl`, preserving the Lock Screen flashlight and camera
  buttons' native force observation, animation, and action paths while removing
  their capability-gated duration fallback on the verified XS Max build.

## 0.1.0-alpha42 - 2026-12-02

- Select Apple's retained physical-force driver for Control Center detail
  presentations as well as module containers.
- Attach the native force/context-menu path to verified
  `CCUIControlTemplateView` custom-control menus instead of excluding every
  non-icon interaction hosted by SpringBoard.
- Treat SpringBoard as enabled when any Home Screen, Control Center,
  notification, or Lock Screen feature is enabled, so disabling Home Screen
  alone no longer disables the independent system UI adapters.

## 0.1.0-alpha41 - 2026-12-02

- Match UIKit's action-scrubbing gate exactly: cancel Pop only when the handoff
  recognizer is Began or Changed and the touch is inside the visible action menu.
  A Peek whose menu view overlaps the initial touch no longer cancels Pop before
  action scrubbing actually begins.

## 0.1.0-alpha40 - 2026-12-02

- Keep evaluating physical pressure after UIKit's action-scrubbing handoff
  recognizer crosses its movement hysteresis. Only a touch actually entering the
  visible action menu now cancels Pop, fixing previews that stopped tracking force
  as soon as the recognizer changed to Began or Changed.

## 0.1.0-alpha39 - 2026-12-02

- Record compact, app-local diagnostics for Pop thresholds, commit routes, and
  rejected presentation candidates when diagnostic logging is enabled, allowing
  failed preview stacks to be identified over SSH without USB unified logging.

## 0.1.0-alpha38 - 2026-12-02

- Extend pressure Pop to presented native context-menu previews that expose UIKit's
  commit delegate bridge but no generated `previewAction`, while still requiring a
  real preview controller and a verified public or private commit callback.
- Refresh the live Pop kill switch immediately when Settings posts its Darwin
  notification instead of waiting for the host application to foreground again.

## 0.1.0-alpha37 - 2026-12-02

- Lock both interactive `D3TBackdropView` and SpringBoard's `UIContextMenuPresentationAnimation` Home Screen blur to iOS 12's exact GPU parameters (`CABackdropLayer.scale = 0.125`, `contentsScale = 1.0`, `reducesCaptureBitDepth = YES`, `inputQuality = "low"`, `zoom = 0.0`, and direct `_setPresentationValue:forKey:` updates without `%orig` overhead).
- Split dimming (`_dimView`) from the filtered `CABackdropLayer` (`_blurView`), hold backdrop opacity until `t = 0.75` during cancel fadeout to eliminate double-vision ghosting, drive interactive icon blur/lift smoothly at locked 60fps via `CADisplayLink` with `exp(-dt / 0.032)` damping, and cache preferences, selectors, classes, and shared haptic feedback off the touch hot path.

## 0.1.0-alpha36 - 2026-12-01

- Replace `_UIBackdropView` incremental transitions with a GPU-native fixed-scale (`0.25`) `CABackdropLayer` + `gaussianBlur` `CAFilter` + `zoom` view (`D3TBackdropView`), eliminating per-frame allocations and IOSurface reallocations.
- Fix the handoff order between `_prepareAnimatablePropertyBasedAnimations` and `endForHandOff`, keep `hidesSourceView` untouched on handoff to eliminate icon ghosting/flicker, animate pre-threshold cancel smoothly over `0.15s`, and raise the reveal deadzone to `0.32` so taps and swipes never trigger blur.

## 0.1.0-alpha35 - 2026-12-01

- Restore iOS 12 Home Screen icon 3D Touch animation in SpringBoard behind `HomeScreenIOS12Animation`: continuous 15pt pressure-driven backdrop blur (`_UIBackdropView`), un-darkened floating icon + badge portal (`1.0 -> 1.05` subtle lift settling to `1.0` when open), seamless blur handoff into the menu transition, critically damped iOS 12 spring timing, and native Pop (`commitState` / 1520) haptic.

## 0.1.0-alpha34 - 2026-12-01

- Allow pressure Pop on any eligible `UIContextMenuInteraction` preview with a native `previewAction` (including targeted-platter previews without a separate `previewViewController`), while excluding `SBIconView` and verifying `UITableView` and `UICollectionView` delegate preview-commit support.
- Track continued touch pressure on `_UIContextMenuActionScrubbingHandoffGestureRecognizer` so Pop still fires when `_UIForceClickInteractionDriver` hands off or cancels after Peek opens, while suppressing Pop if the finger enters menu action scrubbing.
- Synchronize Pop arming and threshold evaluation across the `2.6` force-driver Peek and Pop commit stages.

## 0.1.0-alpha33 - 2026-12-01

- Allow the original iOS 12-style force recognizer configuration while ignoring its modern duration-driven pan callback until UIKit’s separate physical-force target fires.

## 0.1.0-alpha32 - 2026-12-01

- Suppress InputUI’s remote duration-gesture forwarding as well as the local 0.375-second keyboard recognizer, while retaining the separate physical-force callback.
- Restore iOS 12’s `oneFingerForcePressShouldFailWithoutForce = NO` behavior after verifying that its 0.35-second minimum, force state `2`, and `60 / 240 / 320` classifier thresholds are unchanged on iOS 18.7.

## 0.1.0-alpha31 - 2026-12-01

- Select Apple’s retained physical-force activation style for Control Center module presentations.
- Select the compatibility force driver for notification previews while preserving their native Long Look transition.
- Add separate Control Center, notification, and Lock Screen settings; the Lock Screen remains on Apple’s existing capability-gated force path pending runtime evidence.

## 0.1.0-alpha30 - 2026-12-01

- Suppress the keyboard's concrete 0.375-second `_UIPanOrFlickGestureRecognizer` callback while preserving UIKit's separate physical-force gesture.

## 0.1.0-alpha28 - 2026-12-01

- Apply native pressure preview promotion to all injected context menu interactions instead of limiting it to Safari.

## 0.1.0-alpha22 - 2026-12-01

- Add opt-in local keyboard setup and trackpad state tracing to identify which recognizer still responds to touch duration.

## 0.1.0-alpha21 - 2026-12-01

- Enable UIKit's retained keyboard force gesture on the verified pressure-capable XS Max, and require real force before its text-selection press can begin.

## 0.1.0-alpha20 - 2026-12-01

- Route keyboard text-selection setup through UIKit's retained one-finger force interaction on the verified XS Max build.
- Add a Keyboard Force Trackpad switch and exclude the duration recognizer from that force-only installation.

## 0.1.0-alpha19 - 2026-12-01

- Prepare the native preview feedback generator at Peek and trigger its Pop transition before committing the preview.

## 0.1.0-alpha18 - 2026-12-01

- Use UIKit's retained preview feedback generator for the pressure Pop transition, with a native haptic toggle.
- Keep the historical force-state recognizer as the source of Peek and Pop stage decisions.

## 0.1.0-alpha16 - 2026-12-01

- Increase the experimental XS Max Pop threshold from 5.4 to 6.0 after the first on-device two-stage test showed Pop was too easy to trigger.

## 0.1.0-alpha9 - 2026-12-01

- Install Safari's guarded Pop hook at process launch even while the preference is off, so the setting can be enabled later without requiring a reinstall.

## 0.1.0-alpha8 - 2026-12-01

- Add opt-in experimental pressure Pop for rich Safari previews with a native preview action.
- Expose the Safari-only Pop experiment in Settings and reset it with other preferences.

## 0.1.0-alpha7 - 2026-12-01

- Add diagnostic-only tracing for force-driver threshold bands, modern menu visibility, and UIKit's preview commit action.
- Add native per-application context-menu exclusions in Settings.
- Add opt-in local diagnostic logging of context-menu driver attachment and restoration.
- Add a read-only keyboard gesture inventory to Pressure Diagnostic.
## 0.1.0-alpha6 - 2026-12-01

- Refresh Settings when an app returns to the foreground, avoiding driver changes during an active touch.
- Restore the original driver list only while the tweak still owns the override; preserve later changes made by UIKit or the app.
- Retain the original timeout driver instances when changing the Haptic Touch fallback setting.
- Add a modern UIKit preview and commit probe to the diagnostic app.

## 0.1.0-alpha5 - 2026-12-01

- Add an initial mechanism to restore each menu's original driver override when its feature is disabled.
- Post a local process notification for Settings changes.
- Preserve timeout-driver subclasses only when Haptic Touch fallback is enabled.

## 0.1.0-alpha4 - 2026-12-01

- Preserve each UIKit context menu's existing click drivers when adding physical force activation, removing only the native timeout driver when fallback is off.

## 0.1.0-alpha3 - 2026-11-30

- Add an opt-in UIKit context menu scope, initially limited to Safari for device validation.
- Trace the surviving classic Peek and Pop path in the diagnostic app; confirm pressure-driven presentation and native continuous animation on the iPhone XS Max.

## 0.1.0-alpha2 - 2026-11-30

- Package a disabled-by-default rootless tweak and native Settings bundle for the iPhone XS Max on iOS 18.7.
- Route diagnostic context menus through UIKit's retained force click driver when enabled.
- Limit the experimental SpringBoard hook to icon views before Home Screen testing.
- Add SSH deployment, rollback, and crash-listing scripts.

## 0.1.0-alpha1 - 2026-11-30

- Acquired the iPhone XS Max iOS 18.7 public IPSW and began target binary research.
- Added a native iPhone pressure diagnostic app and event-driven shared pressure recognizer.
- Added automated recognizer tests and research, compatibility, and testing documentation.
