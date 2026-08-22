import XCTest

/// The status item, which for an accessory app is the whole way in.
@MainActor
final class StatusItemTests: UITestCase {
    /// What a fresh launch puts on screen, and what its menu offers: a way in, a way out, and a
    /// readout between. Which readout is not a test's to decide; it depends on this machine's
    /// permission.
    func testLaunchesWithNoWindowAndAMenuOfferingTheWayInAndOut() throws {
        let app = XCUIApplication.launched()
        XCTAssertEqual(app.windows.count, 0, "a launch put a window on screen uninvited")

        let lines = app.menuLines()

        XCTAssertEqual(lines.first, "Settings…")
        XCTAssertEqual(lines.last, "Quit")

        let state = try XCTUnwrap(lines.dropFirst().first { !$0.isEmpty }, "no readout under Settings…")
        let readouts = /Off|Not receiving contacts|No contacts yet|\d+ frames from \d+ of \d+ trackpads?/
        XCTAssertNotNil(
            state.wholeMatch(of: readouts),
            "the menu reads \"\(state)\", which is not one of the things it says"
        )
    }

    /// Settings… opens *the* window rather than another each time it is asked.
    func testSettingsOpensTheOneWindow() {
        let app = XCUIApplication.launched()

        XCTAssertEqual(app.openSettings().title, "Tap Tuning")
        XCTAssertEqual(app.openSettings().title, "Tap Tuning")

        XCTAssertEqual(app.windows.count, 1)
    }

    /// Opening the menu writes it again rather than adding to it. Trackpad rows are not counted:
    /// how many are attached is the machine's business.
    func testIsRewrittenEachTimeItOpens() {
        let app = XCUIApplication.launched()

        let opened = app.menuLines()
        XCTAssertEqual(app.menuLines(), opened)
    }
}
