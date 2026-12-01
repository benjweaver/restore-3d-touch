# Research index

Research uses an evidence ladder: target firmware and binary inspection, live target runtime inspection, physical interaction measurement, and only then compatibility claims. A symbol in a static binary is not proof of an active feature.

| Area | Current result | Evidence | Remaining check |
| --- | --- | --- | --- |
| XS Max 18.7 firmware | Public iPhone11,6 build 22H20 IPSW acquired and cache extracted; exact build confirmed by `ideviceinfo` | [iOS 18.7 notes](RESEARCH_IOS18.md) | Cross-check device frameworks against IPSW |
| Force hardware configuration | D331 and D331p firmware payloads declare force support; device UIKit delivers changing `UITouch.force` | [iOS 18.7 notes](RESEARCH_IOS18.md) | Quantify stationary pressure and raw HID mapping |
| UIKitCore pressure path | Force recognizer and click driver persist; native force driver selected on-device and a menu appeared | [iOS 18.7 notes](RESEARCH_IOS18.md) | Measure precise activation and cancellation behavior |
| iOS 12–16 evolution | Original pressure preview state machine and animation methods remain in the 22H20 binary | [historical framework notes](RESEARCH_IOS12_16.md) | Verify runtime reachability of classic Peek and Pop |
| Prior tweaks | FxxkHapticTouch changes duration only; Orion has historic force code with restrictive reuse terms | [tweak notes](RESEARCH_HISTORICAL.md) | None of that code is incorporated |

The current implementation uses UIKit's retained force click driver and leaves the original preview animation path for a separately verified experiment.
