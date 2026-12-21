import XCTest

/// The window, driven on the running app. Every number is its frame, toolbar included.
@MainActor
final class WindowTests: UITestCase {
    // MARK: - The shape it holds

    func testOpensAtTheSizeItWasBuiltWhenNothingIsRemembered() {
        let window = XCUIApplication.launched().openTheWindow()
        let frame = window.frame

        XCTAssertEqual(frame.width, 723)
        XCTAssertEqual(frame.height, 667)
        XCTAssertEqual(window.toolbars.firstMatch.frame.height, 52)
    }

    /// Narrower first: a CI runner's screen has no room to grow the window.
    func testTheWidthDoesNotMoveInEitherDirection() {
        let window = XCUIApplication.launched().openTheWindow()

        let narrowed = window.resized(by: CGVector(dx: -200, dy: -80))
        XCTAssertEqual(narrowed.width, 723)
        XCTAssertLessThan(narrowed.height, 667)

        let widened = window.resized(by: CGVector(dx: 200, dy: 80))
        XCTAssertEqual(widened.width, 723)
        XCTAssertGreaterThan(widened.height, narrowed.height)
    }

    func testTheHeightStopsAtItsMinimum() {
        let window = XCUIApplication.launched().openTheWindow()

        XCTAssertEqual(window.resized(by: CGVector(dx: 0, dy: -400)).height, 470)
    }

    // MARK: - The switch in its titlebar

    /// Present is not enough: a switch pushed into overflow or past the edge still toggles.
    func testTheSwitchIsDrawnInsideTheWindow() {
        let window = XCUIApplication.launched().openTheWindow()

        XCTAssertEqual(window.switches.matching(identifier: OnOffControl.identifier).count, 1)

        let onOff = window.switches[OnOffControl.identifier].frame
        let frame = window.frame
        XCTAssertTrue(
            frame.contains(onOff),
            "the switch is at \(onOff), which is not inside the window at \(frame)"
        )
    }

    /// The menu switch taking a real click is the claim only a running app shows. The titlebar
    /// switch is waited on before the menu is read, and switched back on at the end: the value
    /// lands in the installed app's preferences.
    func testTheTwoSwitchesMoveTogether() throws {
        let app = XCUIApplication.launched()
        let onOff = app.openTheWindow().switches[OnOffControl.identifier]

        onOff.click()
        wait(untilTheSwitch: onOff, reads: 0)
        XCTAssertEqual(app.stateLine(), DebugSummaryCopy.off, "the titlebar switch did not stop the app listening")

        onOff.click()
        wait(untilTheSwitch: onOff, reads: 1)
        XCTAssertNotEqual(app.stateLine(), DebugSummaryCopy.off, "the titlebar switch did not start the app again")

        try app.clickTheHeaderSwitch()
        wait(untilTheSwitch: onOff, reads: 0)
        XCTAssertEqual(app.stateLine(), DebugSummaryCopy.off, "the menu's switch did not stop the app listening")

        try app.clickTheHeaderSwitch()
        wait(untilTheSwitch: onOff, reads: 1)
    }

    private func wait(untilTheSwitch control: XCUIElement, reads value: Int) {
        let reports = expectation(
            for: NSPredicate(format: "value == %d OR value == %@", value, "\(value)"),
            evaluatedWith: control)
        wait(for: [reports], timeout: 5)
    }

    /// Switched off, the strip above says why and the readout steps aside rather than repeat it.
    func testSwitchingOffTradesTheReadoutForTheBannerAndBack() {
        let window = XCUIApplication.launched().openTheWindow()
        let onOff = window.switches[OnOffControl.identifier]

        window.row(forPage: RowID.tuning).click()

        XCTAssertTrue(window.staticTexts[ReadoutCopy.invitation].isThere())

        onOff.click()
        XCTAssertTrue(window.staticTexts[StatusBannerCopy.switchedOff].isThere())
        XCTAssertTrue(window.staticTexts[ReadoutCopy.invitation].isGone())

        onOff.click()
        XCTAssertTrue(window.staticTexts[ReadoutCopy.invitation].isThere())
        XCTAssertTrue(window.staticTexts[StatusBannerCopy.switchedOff].isGone())
    }

    // MARK: - What closing it ends

    /// The evidence is the selected row, not the frame, which is restored from the autosave.
    func testClosingTheWindowReleasesIt() {
        let app = XCUIApplication.launched()
        let window = app.openTheWindow()
        window.row(forPage: RowID.general).click()

        window.closeButton.click()
        XCTAssertEqual(app.windows.count, 0)

        XCTAssertEqual(app.openTheWindow().selectedRowID, RowID.gesture(3))
    }
}

private extension XCUIElement {
    /// Grabbed just inside the corner, since `maxX`, `maxY` is outside the window. A `press` drag
    /// reaches no window on macOS 27.
    func resized(by delta: CGVector) -> CGRect {
        let corner = coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
            .withOffset(CGVector(dx: -2, dy: -2))
        corner.click(forDuration: 0.2, thenDragTo: corner.withOffset(delta))
        return frame
    }
}
