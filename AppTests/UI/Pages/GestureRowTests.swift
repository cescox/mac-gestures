import XCTest

/// A row macOS is using says so, opens its sheet, and *Not Now* closes it; a row with an action
/// asks before removing it. The sheet leaving when the setting is turned off is checked by hand: a
/// launch argument outranks later writes.
@MainActor
final class GestureRowTests: UITestCase {
    func testARowMacOSIsUsingSaysSoAndExplainsOnRequest() {
        let window = XCUIApplication.launched(trackpad: [.fourFingerHorizontal: TrackpadKey.on]).openTheWindow()
        window.row(forPage: RowID.gesture(5)).click()

        window.scrollToTheRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.usedByMacOS), 2, "spaces on four fingers takes left and right, no more")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.noAction), 6, "the click, the taps and the swipes up and down stay the app's")

        window.scrollToTheRow(reading: "Swipe Left").click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        XCTAssertTrue(sheet.staticTexts[SystemGestureSheetCopy.swipeTitle].isThere(), "the sheet is not headed for a swipe")

        sheet.buttons[SystemGestureSheetCopy.notNow].click()
        XCTAssertTrue(sheet.isGone(), "Not Now left the sheet up")
    }

    /// A taken row still drives the pad, which needs the pointer to stay put.
    func testLookUpTakesTheTapsAndLeavesTheSwipes() {
        let window = XCUIApplication.launched(trackpad: [.threeFingerTap: TrackpadKey.on]).openTheWindow()

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.scrollToTheRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.usedByMacOS), 3, "Look up takes each tap count, and only those")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.noAction), 5, "the click and the four swipes stay the app's")

        // Scrolled back into view: the pad covers the first tap row after the scroll to the swipes.
        window.scrollToTheRow(reading: "1 Tap").click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        XCTAssertTrue(sheet.staticTexts[SystemGestureSheetCopy.tapsTitle].isThere(), "the sheet is not headed for the taps as a whole")
        sheet.buttons[SystemGestureSheetCopy.notNow].click()
    }

    /// Removing asks first: the row's menu with a dialog naming the gesture, the sheet by waiting
    /// for Done. Each is cancelled, since a removal would land in the installed app's preferences.
    func testRemovingAnActionAsksFirstAndCancelKeepsIt() {
        let window = XCUIApplication.launched(middleClickOn: [.threeFingerTap]).openTheWindow()
        let row = window.scrollToTheRow(reading: "1 Tap")
        XCTAssertEqual(row.value as? String, ActionCopy.middleClick, "the bound action is not on its row")

        row.rightClick()
        window.menuItems[GestureRowCopy.removeAction].click()
        let dialog = window.sheets.firstMatch
        XCTAssertTrue(dialog.text(reading: GestureRowCopy.removeOneTap).isThere(), "removing from the menu did not ask, naming the gesture")
        dialog.buttons[GestureRowCopy.cancel].click()
        XCTAssertTrue(dialog.isGone(), "Cancel left the dialog up")
        XCTAssertEqual(row.value as? String, ActionCopy.middleClick, "Cancel in the dialog removed the action")

        row.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        sheet.buttons[MappingSheetCopy.removeAction].click()
        XCTAssertTrue(sheet.text(reading: MappingSheetCopy.doneRemoves).isThere(), "the sheet does not say Done removes the action")
        sheet.buttons[MappingSheetCopy.cancel].click()
        XCTAssertTrue(sheet.isGone(), "Cancel left the sheet up")
        XCTAssertEqual(row.value as? String, ActionCopy.middleClick, "Cancel in the sheet removed the action")
    }
}

extension XCUIElement {
    func count(ofButtonsValued value: String) -> Int {
        buttons.matching(NSPredicate(format: "value == %@", value)).count
    }
}
