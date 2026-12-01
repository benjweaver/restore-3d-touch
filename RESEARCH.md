# Research index

Research uses an evidence ladder: target firmware and binary inspection, live target runtime inspection, physical interaction measurement, and only then compatibility claims. A symbol in a static binary is not proof of an active feature.

| Area | Current result | Evidence | Remaining check |
| --- | --- | --- | --- |
| XS Max 18.7 firmware | Public iPhone11,6 build 22H20 IPSW acquired and cache extracted; exact build confirmed by `ideviceinfo` | [iOS 18.7 notes](RESEARCH_IOS18.md) | Cross-check device frameworks against IPSW |
| Force hardware configuration | D331 and D331p firmware payloads declare force support; device UIKit delivers changing `UITouch.force` | [iOS 18.7 notes](RESEARCH_IOS18.md) | Quantify stationary pressure and raw HID mapping |
| UIKitCore pressure path | Force recognizer and click driver persist; native force driver selected on-device and a menu appeared | [iOS 18.7 notes](RESEARCH_IOS18.md) | Measure precise activation and cancellation behavior |
| iOS 12–16 evolution | Original pressure preview state machine and animation methods remain in the 22H20 binary; classic Peek and Pop ran on the primary device | [historical framework notes](RESEARCH_IOS12_16.md), [live legacy trace](RESEARCH_LEGACY.md) | Compare intervening OS versions and generalize beyond the diagnostic probe |
| Prior tweaks | FxxkHapticTouch changes duration only; Orion has historic force code with restrictive reuse terms | [tweak notes](RESEARCH_HISTORICAL.md) | None of that code is incorporated |

The current tweak uses UIKit's retained force click driver. A separate diagnostic registered the original preview API and verified its pressure-driven animation and commit on the primary device; adapting it to modern app previews remains open.
