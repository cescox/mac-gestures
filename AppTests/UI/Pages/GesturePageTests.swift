import XCTest

@MainActor
final class GesturePageTests: UITestCase {
    /// A row claims the demonstration when the pointer reaches it, read through what the pad says
    /// it is performing. Needs the mouse held still: a moving one fails it with a wrong count.
    func testTheRowUnderThePointerPicksWhatThePadPerforms() {
        let window = XCUIApplication.launched().openSettings()

        expect(window.pad, toRead: "Three Fingers, Resting")

        window.hoverTheRow(reading: "1 Tap")
        expect(window.pad, toRead: "Three Fingers, 1 Tap")

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.hoverTheRow(reading: "3 Taps")
        expect(window.pad, toRead: "Three Fingers, 3 Taps")
    }

    func testTheSwipesBoxIsUnderTheTapsAndASwipeRowIsPerformed() {
        let window = XCUIApplication.launched().openSettings()

        XCTAssertTrue(window.staticTexts["Swipes"].isThere(), "no Swipes heading on the page")
        for direction in ["Swipe Left", "Swipe Right", "Swipe Up", "Swipe Down"] {
            XCTAssertTrue(window.staticTexts[direction].isThere(), "no row reads \(direction)")
        }

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.hoverTheRow(reading: "Swipe Left")
        expect(window.pad, toRead: "Three Fingers, Swipe Left")
    }

    /// Waited for: the pointer arriving and the pad following it are two run-loop turns.
    private func expect(_ pad: XCUIElement, toRead announcement: String) {
        let reads = expectation(
            for: NSPredicate(format: "label == %@", announcement), evaluatedWith: pad)
        wait(for: [reads], timeout: 5)
    }
}
