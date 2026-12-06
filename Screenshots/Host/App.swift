import SwiftUI

/// The app the UI test is installed with. It does nothing itself; the test
/// drives Settings.
@main
struct HostApp: App {
    init() {
        // The device runs unattended, so the screen must not lock mid-run.
        UIApplication.shared.isIdleTimerDisabled = true
    }

    var body: some Scene {
        WindowGroup { Text("Depiction screenshots") }
    }
}
