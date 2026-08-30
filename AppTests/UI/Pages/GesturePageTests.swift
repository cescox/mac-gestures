import XCTest

@MainActor
final class GesturePageTests: UITestCase {
    /// A row claims the demonstration when the pointer reaches it, read through what the pad says
    /// it is performing. Needs the mouse held still: a moving one fails it with a wrong count.
    func testTheRowUnderThePointerPicksWhatThePadPerforms() {
        let window = XCUIApplication.launched().openSettings()

        // The pad performs a single tap until a row is reached.
        expect(window.pad, toRead: "Three Fingers, 1 Tap")

        window.hoverTheRow(reading: "2 Taps")
        expect(window.pad, toRead: "Three Fingers, 2 Taps")

        window.hoverTheRow(reading: "3 Taps")
        expect(window.pad, toRead: "Three Fingers, 3 Taps")
    }

    /// Waited for: the pointer arriving and the pad following it are two run-loop turns.
    private func expect(_ pad: XCUIElement, toRead announcement: String) {
        let reads = expectation(
            for: NSPredicate(format: "label == %@", announcement), evaluatedWith: pad)
        wait(for: [reads], timeout: 5)
    }
}

private extension XCUIElement {
    var pad: XCUIElement { descendants(matching: .any)[PadControl.demo] }

    /// A frame can be read from a disabled element, where a hover cannot be sent to one.
    func hoverTheRow(reading text: String) {
        let row = staticTexts[text]
        XCTAssertTrue(row.isThere(), "no row reads \(text)")
        let middle = CGPoint(x: row.frame.midX, y: row.frame.midY)
        coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: middle.x - frame.minX, dy: middle.y - frame.minY))
            .hover()
    }
}
