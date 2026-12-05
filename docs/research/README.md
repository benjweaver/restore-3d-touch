# Research index

Research uses an evidence ladder: target firmware and binary inspection, live target runtime inspection, physical interaction measurement, and only then compatibility claims. A symbol in a static binary is not proof of an active feature.

| Area | Current result | Evidence | Remaining check |
| --- | --- | --- | --- |
| XS Max 18.7 firmware | Public iPhone11,6 build 22H20 IPSW acquired and cache extracted; exact build confirmed by `ideviceinfo` | [iOS 18.7 notes](ios18.md) | Cross-check device frameworks against IPSW |
| Force hardware configuration | D331 and D331p firmware payloads declare force support; device UIKit delivers changing `UITouch.force` | [iOS 18.7 notes](ios18.md) | Quantify stationary pressure and raw HID mapping |
| UIKitCore pressure path | Force recognizer and click driver persist; native force driver selected on-device and a menu appeared | [iOS 18.7 notes](ios18.md) | Measure precise activation and cancellation behavior |
| iOS 12–16 evolution | Original pressure preview state machine and animation methods remain in the 22H20 binary; classic Peek and Pop ran on the primary device | [historical framework notes](ios12-16.md), [live legacy trace](legacy-peek-pop.md) | Compare intervening OS versions and generalize beyond the diagnostic probe |
| Lock Screen and Control Center | Activation style 4 maps to Apple's retained physical-force driver; the tweak selects it per feature | [system UI notes](system-ui.md) | Broader control-by-control coverage |
| Keyboard force trackpad | `_UITextSelectionForceGesture` still reads `UITouch.force`, the tweak loads in InputUI, and pressure-only activation was confirmed on the device | [keyboard notes](keyboard.md) | Other keyboards and input modes |
| Prior tweaks | FxxkHapticTouch changes duration only; Orion has historic force code with restrictive reuse terms | [tweak notes](prior-tweaks.md) | None of that code is incorporated |

The current tweak uses UIKit's retained force click driver. A separate diagnostic registered the original preview API and verified its pressure-driven animation and commit on the primary device; adapting it to modern app previews remains open.
