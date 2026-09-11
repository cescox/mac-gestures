import XCTest

/// The window, driven on the running app. Every number is its frame, toolbar included.
@MainActor
final class WindowTests: UITestCase {
    // MARK: - The shape it holds

    func testOpensAtTheSizeItWasBuiltWhenNothingIsRemembered() {
        let window = XCUIApplication.launched().openSettings()
        let frame = window.frame

        XCTAssertEqual(frame.width, 723)
        XCTAssertEqual(frame.height, 614)
        XCTAssertEqual(window.toolbars.firstMatch.frame.height, 52)
    }

    func testTheWidthDoesNotMoveInEitherDirection() {
        let window = XCUIApplication.launched().openSettings()

        let widened = window.resized(by: CGVector(dx: 200, dy: 80))
        XCTAssertEqual(widened.width, 723)
        // The height is what witnesses the drag: a gesture that never took hold of the corner would
        // leave the width alone too, and read as a refusal to widen.
        XCTAssertGreaterThan(widened.height, 614)

        let narrowed = window.resized(by: CGVector(dx: -200, dy: -80))
        XCTAssertEqual(narrowed.width, 723)
        XCTAssertLessThan(narrowed.height, widened.height)
    }

    func testTheHeightStopsAtItsMinimum() {
        let window = XCUIApplication.launched().openSettings()

        XCTAssertEqual(window.resized(by: CGVector(dx: 0, dy: -400)).height, 470)
    }

    // MARK: - The switch in its titlebar

    /// The switch has to be inside the window, not merely present: one drawn past the trailing edge
    /// still exists and toggles.
    func testTheSwitchIsDrawnInsideTheWindow() {
        let window = XCUIApplication.launched().openSettings()

        XCTAssertEqual(window.switches.count, 1)

        let onOff = window.switches.firstMatch.frame
        let frame = window.frame
        XCTAssertTrue(
            frame.contains(onOff),
            "the switch is at \(onOff), which is not inside the window at \(frame)"
        )
    }

    /// The switch is waited on before the menu is read: it follows on the run loop's next turn, not
    /// inside the click.
    func testTheSwitchTurnsListeningOffAndBackOn() {
        let app = XCUIApplication.launched()
        let onOff = app.openSettings().switches.firstMatch

        onOff.click()
        wait(untilTheSwitch: onOff, reads: 0)
        XCTAssertEqual(app.stateLine(), "Off")

        onOff.click()
        wait(untilTheSwitch: onOff, reads: 1)
        XCTAssertNotEqual(app.stateLine(), "Off")
    }

    private func wait(untilTheSwitch control: XCUIElement, reads value: Int) {
        let reports = expectation(
            for: NSPredicate(format: "value == %d OR value == %@", value, "\(value)"),
            evaluatedWith: control)
        wait(for: [reports], timeout: 5)
    }

    /// Waited for: the titlebar follows on the run loop's next turn, not inside the click. Either
    /// encoding of off is accepted, whichever one XCUITest surfaces an `NSSwitch` as.
    func testTheMenuSwitchMovesTheOneInTheTitlebar() throws {
        let app = XCUIApplication.launched()
        let onOff = app.openSettings().switches.firstMatch

        try app.clickTheHeaderSwitch()

        let off = expectation(
            for: NSPredicate(format: "value == 0 OR value == '0'"), evaluatedWith: onOff)
        wait(for: [off], timeout: 5)

        // Switched back on before this ends: the value lands in the installed app's preferences.
        try app.clickTheHeaderSwitch()

        let on = expectation(
            for: NSPredicate(format: "value == 1 OR value == '1'"), evaluatedWith: onOff)
        wait(for: [on], timeout: 5)
    }

    func testTheSwitchOverridesTheReadoutAndRestoresTheInvitation() {
        let window = XCUIApplication.launched().openSettings()
        let onOff = window.switches.firstMatch

        // The readout is Tap Tuning's, and a window opens on the first gesture.
        window.row(forPage: RowID.tapTuning).click()

        XCTAssertTrue(window.staticTexts["Tap your trackpad to try it out"].isThere())

        onOff.click()
        XCTAssertTrue(window.staticTexts["\(Self.appName) isn't listening right now"].isThere())

        onOff.click()
        XCTAssertTrue(window.staticTexts["Tap your trackpad to try it out"].isThere())
    }

    // MARK: - What closing it ends

    /// The evidence is the selected row, not the frame, which is restored from the autosave.
    func testClosingTheWindowReleasesIt() {
        let app = XCUIApplication.launched()
        let window = app.openSettings()
        window.row(forPage: RowID.general).click()

        window.closeButton.click()
        XCTAssertEqual(app.windows.count, 0)

        XCTAssertEqual(app.openSettings().selectedRowID, RowID.gesture(3))
    }
}

private extension XCUIElement {
    /// Grabbed just inside the corner: the point at `maxX`, `maxY` is outside the window, so
    /// pressing there hits the desktop.
    func resized(by delta: CGVector) -> CGRect {
        let corner = coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
            .withOffset(CGVector(dx: -2, dy: -2))
        corner.press(forDuration: 0.2, thenDragTo: corner.withOffset(delta))
        return frame
    }
}
