import XCTest

/// Walks Native 3D Touch's settings in the Settings app and attaches a
/// screenshot of each page, then Peeks and Pops the test image with XCTest's
/// pressure press. The capture script screenshots the device from the Mac
/// between the "SCREENSHOTS: capture" log lines, while the Peek is held.
///
/// The rows inside the tweak's settings list aren't in XCTest's element tree,
/// so they're tapped by position: fractions of the screen measured on an
/// iPhone XS Max at the default text size. Check the screenshots on any other
/// device or text size.
final class DepictionScreenshots: XCTestCase {
    private let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    private let tweakTitle = "Native 3D Touch"

    override func setUp() {
        continueAfterFailure = false
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        settings.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y))
    }

    /// A press with the given pressure (0 to 1) through XCTest's private
    /// `_pressWithPressure:…` on XCUICoordinate. Fails the test if this XCTest
    /// doesn't have it.
    private func press(_ coordinate: XCUICoordinate, pressure: Double, hold: Double) {
        let selector = NSSelectorFromString(
            "_pressWithPressure:pressDuration:holdDuration:releaseDuration:activityTitle:")
        guard coordinate.responds(to: selector) else {
            XCTFail("This XCTest has no pressure press")
            return
        }
        typealias Press = @convention(c) (
            AnyObject, Selector, Double, Double, Double, Double, NSString
        ) -> Void
        let pressFunction = unsafeBitCast(coordinate.method(for: selector), to: Press.self)
        pressFunction(coordinate, selector, pressure, 0.4, hold, 0.2, "Press" as NSString)
    }

    private var pageTitle: String {
        settings.navigationBars.firstMatch.identifier
    }

    private func back() {
        settings.navigationBars.buttons.firstMatch.tap()
        sleep(1)
    }

    /// Opens the tweak's root settings page from wherever Settings was left.
    private func openTweakSettings() {
        settings.activate()
        sleep(2)
        for _ in 0..<4 where pageTitle != tweakTitle && pageTitle != "Settings" {
            back()
        }
        if pageTitle == "Settings" {
            // Scroll with plain drags: querying the whole Settings app to swipe
            // it can time out on a device with many settings panes.
            let row = settings.cells.staticTexts[tweakTitle]
            for _ in 0..<12 where !(row.exists && row.isHittable) {
                point(0.5, 0.8).press(forDuration: 0.05, thenDragTo: point(0.5, 0.3))
                sleep(1)
            }
            row.tap()
            sleep(2)
        }
        XCTAssertEqual(pageTitle, tweakTitle, "Couldn't open \(tweakTitle)'s settings")
    }

    func testCaptureDepictionScreenshots() throws {
        openTweakSettings()
        shot("settings")

        point(0.5, 0.5).tap() // Features
        sleep(2)
        shot("features")
        back()

        point(0.5, 0.45).tap() // Test 3D Touch
        sleep(2)
        shot("test-page")

        let image = point(0.5, 0.3) // the landscape image
        NSLog("SCREENSHOTS: capture start")
        press(image, pressure: 0.5, hold: 6)
        NSLog("SCREENSHOTS: capture end")
        sleep(1)

        press(image, pressure: 1.0, hold: 1.5)
        sleep(2)
        shot("pop")

        // Leave Settings where it started: dismiss Pop and go back.
        let done = settings.buttons["Done"]
        if done.exists { done.tap() }
        sleep(1)
        back()
    }
}
