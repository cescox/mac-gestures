import XCTest

/// The two launches that put a window on screen unasked: a first launch, and one the app cannot
/// work in.
@MainActor
final class LaunchTests: UITestCase {
    /// A first launch opens the window at the page `Settings…` would open.
    func testAFirstLaunchOpensTheWindowItself() {
        let app = XCUIApplication.launched(hasLaunchedBefore: false)

        let window = app.windows.firstMatch
        XCTAssertTrue(window.isThere(), "a first launch put no window on screen")
        XCTAssertEqual(window.title, "Three Fingers")
    }

    /// A launch macOS will not let the app work in opens the window, says so on a sheet, and goes
    /// on saying so in the banner. The remedy is read, never pressed.
    func testALaunchThatCannotWorkOpensTheWindowAndKeepsSayingSo() {
        let app = XCUIApplication.launched(refusingInputMonitoring: true)

        let window = app.windows.firstMatch
        XCTAssertTrue(window.isThere(), "a launch that cannot work put no window on screen")

        // The menu bar says it too; which line it is belongs to `StatusIconTests`.
        XCTAssertEqual(
            app.statusItems.firstMatch.label, "\(Self.appName), \(Self.appName) can't see your taps yet",
            "the menu bar says nothing about an app that cannot work"
        )

        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "nothing came up to say the permission is missing")
        XCTAssertTrue(sheet.staticTexts["\(Self.appName) needs one permission"].isThere())
        XCTAssertTrue(sheet.buttons["Allow Input Monitoring…"].exists, "the sheet offers no remedy")

        sheet.buttons["Not Now"].click()

        XCTAssertTrue(window.staticTexts["\(Self.appName) can't see your taps yet"].isThere())
        XCTAssertTrue(window.buttons["Allow Input Monitoring…"].exists, "the banner offers no remedy")
    }
}
