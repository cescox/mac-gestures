import XCTest

/// A gesture row driven on the running app, with trackpad options passed as launch arguments. Pins
/// the wiring, not the words. The sheet leaving when the setting is turned off is checked by hand:
/// a launch argument outranks later writes.
@MainActor
final class GestureRowTests: UITestCase {
    func testNothingOnLeavesEveryRowToTheApp() {
        let window = XCUIApplication.launched().openSettings()
        window.row(forPage: RowID.gesture(5)).click()

        XCTAssertFalse(window.staticTexts[Self.usedByMacOS].isThere(within: 1), "a row says macOS has it with nothing on")
    }

    func testARowMacOSIsUsingSaysSoAndExplainsOnRequest() {
        let window = XCUIApplication.launched(trackpad: [.fourFingerHorizontal: TrackpadKey.on]).openSettings()
        window.row(forPage: RowID.gesture(5)).click()

        _ = window.gestureRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofStaticTextsReading: Self.usedByMacOS), 2, "spaces on four fingers takes left and right, no more")
        XCTAssertEqual(window.count(ofButtonsNamed: Self.addAction), 5, "the taps and the swipes up and down stay the app's")

        _ = window.gestureRow(reading: "Swipe Left")
        window.buttons[Self.moreInfo].firstMatch.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the ⓘ opened no sheet")
        XCTAssertTrue(sheet.staticTexts["macOS is using this swipe"].isThere(), "the sheet is not headed for a swipe")
        XCTAssertTrue(sheet.staticTexts["To use it in \(Self.appName):"].isThere(), "the sheet has no lead-in")

        sheet.buttons["Not Now"].click()
        XCTAssertFalse(sheet.isThere(within: 1), "Not Now left the sheet up")
    }

    /// A taken row still drives the pad, which needs the pointer to stay put.
    func testLookUpTakesTheTapsAndLeavesTheSwipes() {
        let window = XCUIApplication.launched(trackpad: [.threeFingerTap: TrackpadKey.on]).openSettings()

        window.hoverTheRow(reading: "2 Taps")
        let reads = expectation(
            for: NSPredicate(format: "label == %@", "Three Fingers, 2 Taps"), evaluatedWith: window.pad)
        wait(for: [reads], timeout: 5)

        _ = window.gestureRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofStaticTextsReading: Self.usedByMacOS), 3, "Look up takes each tap count, and only those")
        XCTAssertEqual(window.count(ofButtonsNamed: Self.addAction), 4, "the four swipes stay the app's")

        // Scrolled back into view: the pad covers the first tap row after the scroll to the swipes.
        _ = window.gestureRow(reading: "1 Tap")
        window.buttons[Self.moreInfo].firstMatch.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the ⓘ opened no sheet")
        XCTAssertTrue(sheet.staticTexts["macOS is using three-finger taps"].isThere(), "the sheet is not headed for the taps as a whole")
        XCTAssertTrue(sheet.staticTexts["To use them in \(Self.appName):"].isThere(), "the sheet has no lead-in")
        sheet.buttons["Not Now"].click()
    }

    /// The vertical key does not say which of the two is on; the Dock's own switch does.
    func testTheDockSwitchTellsMissionControlFromAppExpose() {
        let window = XCUIApplication.launched(
            trackpad: [.threeFingerVertical: TrackpadKey.on], dock: [.missionControl: true]
        ).openSettings()

        _ = window.gestureRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofStaticTextsReading: Self.usedByMacOS), 1, "Mission Control takes the swipe up and nothing else")
        XCTAssertEqual(window.count(ofButtonsNamed: Self.addAction), 6, "the taps and the other three swipes stay the app's")

        window.buttons[Self.moreInfo].firstMatch.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the ⓘ opened no sheet")
        XCTAssertTrue(
            sheet.staticTexts["Turn off “Mission Control”, or set it to Swipe Up with Four Fingers."].isThere(),
            "the sheet does not name Mission Control alone")
        sheet.buttons["Not Now"].click()
    }

    private static let usedByMacOS = "Used by macOS"
    private static let moreInfo = "More Info…"
    private static let addAction = "Add Action…"
}

extension XCUIElement {
    /// A SwiftUI `Text` on macOS carries its words as the value and leaves the label empty. The
    /// subscript also matches identifier and title, so it cannot be used to count.
    func count(ofStaticTextsReading text: String) -> Int {
        staticTexts.matching(NSPredicate(format: "value == %@", text)).count
    }

    func count(ofButtonsNamed name: String) -> Int {
        buttons.matching(NSPredicate(format: "label == %@", name)).count
    }
}
