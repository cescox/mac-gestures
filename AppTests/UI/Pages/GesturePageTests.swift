import XCTest

@MainActor
final class GesturePageTests: UITestCase {
    /// A row claims the demonstration when the pointer reaches it, read through what the pad says
    /// it is performing. Needs the mouse held still: a moving one fails it with a wrong count.
    func testTheRowUnderThePointerPicksWhatThePadPerforms() {
        let window = XCUIApplication.launched().openTheWindow()

        expect(window.pad, toRead: "Three Fingers, Resting")

        window.hoverTheRow(reading: "1 Tap")
        expect(window.pad, toRead: "Three Fingers, 1 Tap")

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.hoverTheRow(reading: "3 Taps")
        expect(window.pad, toRead: "Three Fingers, 3 Taps")
    }

    /// The row Tab moves the focus to claims the pad, so the keyboard shows each gesture too.
    func testTheRowTabReachesPicksWhatThePadPerforms() {
        let window = XCUIApplication.launched().openTheWindow()
        expect(window.pad, toRead: "Three Fingers, Resting")

        for _ in 0..<8 where window.pad.label != "Three Fingers, Click" {
            window.typeKey(.tab, modifierFlags: [])
        }
        expect(window.pad, toRead: "Three Fingers, Click")

        window.typeKey(.tab, modifierFlags: [])
        expect(window.pad, toRead: "Three Fingers, 1 Tap")
    }

    func testTheClickRowIsPerformedAndOpensTheActionSheet() {
        let window = XCUIApplication.launched().openTheWindow()

        window.hoverTheRow(reading: "Click")
        expect(window.pad, toRead: "Three Fingers, Click")

        window.scrollToTheRow(reading: "Click").click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the Click row opened no sheet")
        sheet.buttons[MappingSheetCopy.cancel].click()
        XCTAssertTrue(sheet.isGone(), "Cancel left the sheet up")
    }

    func testTheSwipesBoxIsUnderTheTapsAndASwipeRowIsPerformed() {
        let window = XCUIApplication.launched().openTheWindow()

        for direction in ["Swipe Left", "Swipe Right", "Swipe Up", "Swipe Down"] {
            XCTAssertTrue(window.buttons[direction].isThere(), "no row reads \(direction)")
        }

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.hoverTheRow(reading: "Swipe Left")
        expect(window.pad, toRead: "Three Fingers, Swipe Left")
    }

    /// Its own box between the taps and the swipes, off until someone turns it on.
    func testTheMiddleDragSwitchSitsBetweenTheTapsAndTheSwipes() {
        let window = XCUIApplication.launched().openTheWindow()

        let middleDrag = window.switches[GestureRowCopy.middleDrag]
        XCTAssertTrue(middleDrag.isThere(), "no Middle Drag switch on the page")
        XCTAssertEqual(middleDrag.value as? Int, 0, "Middle Drag is on before anyone turned it on")

        let (taps, swipes) = (window.buttons["3 Taps"].frame, window.buttons["Swipe Left"].frame)
        let box = middleDrag.frame
        XCTAssertTrue(taps.maxY < box.minY && box.maxY < swipes.minY, "Middle Drag at \(box) is not between the taps at \(taps) and the swipes at \(swipes)")
    }
}
