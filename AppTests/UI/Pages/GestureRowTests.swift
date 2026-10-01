import XCTest

/// A row macOS is using says so, opens its sheet, and *Not Now* closes it. The sheet leaving when
/// the setting is turned off is checked by hand: a launch argument outranks later writes.
@MainActor
final class GestureRowTests: UITestCase {
    func testARowMacOSIsUsingSaysSoAndExplainsOnRequest() {
        let window = XCUIApplication.launched(trackpad: [.fourFingerHorizontal: TrackpadKey.on]).openTheWindow()
        window.row(forPage: RowID.gesture(5)).click()

        window.scrollToTheRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofButtonsValued: Self.usedByMacOS), 2, "spaces on four fingers takes left and right, no more")
        XCTAssertEqual(window.count(ofButtonsValued: Self.addAction), 6, "the click, the taps and the swipes up and down stay the app's")

        window.scrollToTheRow(reading: "Swipe Left").click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        XCTAssertTrue(sheet.staticTexts["macOS is using this swipe"].isThere(), "the sheet is not headed for a swipe")

        sheet.buttons[SystemGestureControl.notNow].click()
        XCTAssertFalse(sheet.isThere(within: 1), "Not Now left the sheet up")
    }

    /// A taken row still drives the pad, which needs the pointer to stay put.
    func testLookUpTakesTheTapsAndLeavesTheSwipes() {
        let window = XCUIApplication.launched(trackpad: [.threeFingerTap: TrackpadKey.on]).openTheWindow()

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.scrollToTheRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofButtonsValued: Self.usedByMacOS), 3, "Look up takes each tap count, and only those")
        XCTAssertEqual(window.count(ofButtonsValued: Self.addAction), 5, "the click and the four swipes stay the app's")

        // Scrolled back into view: the pad covers the first tap row after the scroll to the swipes.
        window.scrollToTheRow(reading: "1 Tap").click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        XCTAssertTrue(sheet.staticTexts["macOS is using three-finger taps"].isThere(), "the sheet is not headed for the taps as a whole")
        sheet.buttons[SystemGestureControl.notNow].click()
    }

    private static let usedByMacOS = "Used by macOS"
    private static let addAction = "Add Action"
}

extension XCUIElement {
    /// A SwiftUI `Text` on macOS carries its words as the value and leaves the label empty. The
    /// subscript also matches identifier and title, so it cannot be used to count.
    func count(ofStaticTextsReading text: String) -> Int {
        staticTexts.matching(NSPredicate(format: "value == %@", text)).count
    }

    /// A gesture row is a button named for its gesture, with what it does as its value.
    func count(ofButtonsValued value: String) -> Int {
        buttons.matching(NSPredicate(format: "value == %@", value)).count
    }
}
