import XCTest

/// A row macOS or Middle Drag is using says so, opens its sheet, and *Not Now* closes it, as does
/// Zoom's warning beside Middle Drag; a row with an action asks before removing it. The sheet
/// moving on to the action when the setting is turned off is checked by hand: a launch argument
/// outranks later writes.
@MainActor
final class GestureRowTests: UITestCase {
    func testARowMacOSIsUsingSaysSoAndExplainsOnRequest() {
        let window = XCUIApplication.launched(trackpad: [.fourFingerHorizontal: TrackpadKey.on]).openTheWindow()
        window.row(forPage: RowID.gesture(5)).click()

        window.scrollToTheRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.usedByMacOS), 3, "spaces on four fingers takes left and right and Middle Drag, no more")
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

    /// Read from what is stored; never switched here, nor turned off from the sheet, as the write
    /// would land in the installed app's preferences.
    func testMiddleDragOnTakesItsPagesSwipesAndExplainsOnRequest() {
        let window = XCUIApplication.launched(middleClickOn: [.threeFingerMove]).openTheWindow()
        XCTAssertEqual(window.switches[GestureRowCopy.middleDrag].value as? Int, 1, "Middle Drag stored on reads off")

        window.scrollToTheRow(reading: "Swipe Down")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.usedByMiddleDrag), 4, "Middle Drag on does not take every swipe of its page")

        window.scrollToTheRow(reading: "Swipe Left").click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.staticTexts[MiddleDragSheetCopy.title].isThere(), "the swipe row opened no sheet saying Middle Drag has it")
        XCTAssertTrue(sheet.buttons[MiddleDragSheetCopy.turnOff].isThere(), "the sheet offers no way to turn Middle Drag off")
        sheet.buttons[SystemGestureSheetCopy.notNow].click()
        XCTAssertTrue(sheet.isGone(), "Not Now left the sheet up")

        window.row(forPage: RowID.gesture(4)).click()
        XCTAssertEqual(window.switches[GestureRowCopy.middleDrag].value as? Int, 0, "Middle Drag on three fingers turned it on for four")
        XCTAssertEqual(window.count(ofButtonsValued: GestureRowCopy.usedByMiddleDrag), 0, "Middle Drag on three fingers took the swipes of four")
    }

    /// Zoom's scroll gesture takes the drag with its key held, so the switch wears a warning that
    /// explains, and clicking it leaves the switch alone.
    func testZoomsScrollGestureWarnsBesideMiddleDragAndExplainsOnRequest() {
        let window = XCUIApplication.launched(
            middleClickOn: [.threeFingerMove], zoomingWith: Self.option
        ).openTheWindow()
        let middleDrag = window.switches[GestureRowCopy.middleDrag]
        XCTAssertEqual(middleDrag.value as? Int, 1, "Middle Drag stored on reads off")

        let warning = window.buttons[SystemGestureSheetCopy.zoomsWithOption]
        XCTAssertTrue(warning.isThere(), "Middle Drag on shows no warning while Zoom zooms with ⌥")
        warning.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.staticTexts[SystemGestureSheetCopy.zoomsWithOption].isThere(), "the warning opened no sheet naming the key")
        XCTAssertTrue(sheet.buttons[SystemGestureSheetCopy.openZoomSettings].exists, "the sheet does not send to Zoom's settings")
        sheet.buttons[SystemGestureSheetCopy.notNow].click()
        XCTAssertTrue(sheet.isGone(), "Not Now left the sheet up")
        XCTAssertEqual(middleDrag.value as? Int, 1, "clicking the warning moved the switch")
    }

    /// `CGEventFlags.maskAlternate`, as Zoom's pop-up stores Option.
    private static let option = 0x80000

    /// A drag goes every way, so one swipe setting on its fingers is enough to take the row.
    func testMiddleDragMacOSIsUsingSaysSoAndExplainsOnRequest() {
        let window = XCUIApplication.launched(trackpad: [.fourFingerHorizontal: TrackpadKey.on]).openTheWindow()
        window.row(forPage: RowID.gesture(4)).click()

        XCTAssertFalse(window.switches[GestureRowCopy.middleDrag].exists, "Middle Drag offers its switch while macOS has its fingers")
        window.scrollToTheRow(reading: GestureRowCopy.middleDrag).click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.staticTexts[SystemGestureSheetCopy.fourFingerSwipesTitle].isThere(), "the Middle Drag row opened no sheet saying macOS has four-finger swipes")
        XCTAssertTrue(sheet.buttons[SystemGestureSheetCopy.openTrackpadSettings].exists, "the sheet does not send to the Trackpad pane, where the swipe setting is")
        sheet.buttons[SystemGestureSheetCopy.notNow].click()
        XCTAssertTrue(sheet.isGone(), "Not Now left the sheet up")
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
