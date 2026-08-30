import XCTest

/// The status item, which for an accessory app is the whole way in.
@MainActor
final class StatusItemTests: UITestCase {
    /// Nothing on screen but the status item, and a menu offering a way in and out.
    func testLaunchesWithNoWindowAndAMenuOfferingTheWayInAndOut() throws {
        let app = XCUIApplication.launched()
        XCTAssertEqual(app.windows.count, 0, "a launch put a window on screen uninvited")

        let lines = app.menuLines()
        XCTAssertTrue(lines.contains("Settings…"), "the menu offers no way in")
        XCTAssertEqual(lines.last, "Quit")

        let state = try XCTUnwrap(
            XCUIApplication.stateLine(in: lines), "no summary under the Debug heading")
        let summaries = /Off|The tap would not start|No contacts yet|\d+ samples from \d+ of \d+ trackpads?/
        XCTAssertNotNil(
            state.wholeMatch(of: summaries),
            "the menu reads \"\(state)\", which is not one of the things it says"
        )
    }

    func testSettingsOpensTheOneWindow() {
        let app = XCUIApplication.launched()

        XCTAssertEqual(app.openSettings().title, "Three Fingers")
        XCTAssertEqual(app.openSettings().title, "Three Fingers")

        XCTAssertEqual(app.windows.count, 1)
    }

    /// Opening the menu twice reads the same: it is brought up to date, not added to.
    func testReadsTheSameEachTimeItOpens() {
        let app = XCUIApplication.launched()

        let opened = app.menuLines()
        XCTAssertEqual(app.menuLines(), opened)
    }

    /// A menu runs its own event tracking, so only a running app shows that a click reaches the
    /// switch. Read back through the Debug summary, not the switch. Switched back on before it
    /// ends: the value lands in the installed app's preferences.
    func testTheHeaderSwitchTurnsTheAppOffAndBackOn() throws {
        let app = XCUIApplication.launched()
        XCTAssertNotEqual(app.stateLine(), "Off", "launched switched off")

        try app.clickTheHeaderSwitch()
        XCTAssertEqual(app.stateLine(), "Off", "the switch did not stop the app listening")

        try app.clickTheHeaderSwitch()
        XCTAssertNotEqual(app.stateLine(), "Off", "the switch did not start the app again")
    }
}
