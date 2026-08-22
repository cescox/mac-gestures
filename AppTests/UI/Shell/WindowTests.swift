import XCTest

/// The window, driven on the running app. Every number is its frame, toolbar included.
@MainActor
final class WindowTests: UITestCase {
    // MARK: - The shape it holds

    func testOpensAtTheSizeItWasBuiltWhenNothingIsRemembered() {
        let window = XCUIApplication.launched().openSettings()
        let frame = window.frame

        XCTAssertEqual(frame.width, 723)
        XCTAssertEqual(frame.height, 640)
        XCTAssertEqual(window.toolbars.firstMatch.frame.height, 52)
    }

    func testTheWidthDoesNotMoveInEitherDirection() {
        let window = XCUIApplication.launched().openSettings()

        let widened = window.resized(by: CGVector(dx: 200, dy: 80))
        XCTAssertEqual(widened.width, 723)
        // The height is what witnesses the drag: a gesture that never took hold of the corner would
        // leave the width alone too, and read as a refusal to widen.
        XCTAssertGreaterThan(widened.height, 640)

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

    func testTheSwitchTurnsListeningOffAndBackOn() {
        let app = XCUIApplication.launched()
        let onOff = app.openSettings().switches.firstMatch

        onOff.click()
        XCTAssertEqual(app.stateLine(), "Off")

        onOff.click()
        XCTAssertNotEqual(app.stateLine(), "Off")
    }

    // MARK: - What closing it ends

    /// The evidence is the selected row, not the frame, which is restored from the autosave.
    func testClosingTheWindowReleasesIt() {
        let app = XCUIApplication.launched()
        let window = app.openSettings()
        window.staticTexts["Four Fingers"].click()

        window.closeButton.click()
        XCTAssertEqual(app.windows.count, 0)

        XCTAssertEqual(app.openSettings().selectedRow, "Tap Tuning")
    }
}

private extension XCUIElement {
    /// The close path that exists however the app is configured.
    var closeButton: XCUIElement { buttons["_XCUI:CloseWindow"] }

    /// Grabbed just inside the corner: the point at `maxX`, `maxY` is outside the window.
    /// Resolved against the frame as it is now, so a second call drags from where the first ended.
    func resized(by delta: CGVector) -> CGRect {
        let corner = coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 1))
            .withOffset(CGVector(dx: -2, dy: -2))
        corner.press(forDuration: 0.2, thenDragTo: corner.withOffset(delta))
        return frame
    }
}
