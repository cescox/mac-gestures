import XCTest

/// The status item, which for an accessory app is the whole of the way in.
@MainActor
final class StatusItemTests: UITestCase {
    /// Nothing on screen but the status item, and a menu offering a way in and out.
    func testLaunchesWithNoWindowAndAMenuOfferingTheWayInAndOut() {
        let app = XCUIApplication.launched()
        XCTAssertEqual(app.windows.count, 0, "a launch put a window on screen uninvited")

        let lines = app.menuLines()
        XCTAssertTrue(lines.contains(StatusMenuCopy.settings), "the menu offers no way in")
        XCTAssertTrue(lines.contains(StatusMenuCopy.quit), "the menu offers no way out")
    }

    func testSettingsOpensTheOneWindow() {
        let app = XCUIApplication.launched()

        XCTAssertEqual(app.openTheWindowFromTheStatusMenu().title, "Three Fingers")
        XCTAssertEqual(app.openTheWindowFromTheStatusMenu().title, "Three Fingers")

        XCTAssertEqual(app.windows.count, 1)
    }
}
