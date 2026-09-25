import XCTest

@MainActor
final class SidebarTests: UITestCase {
    /// Needs a machine with nothing bound, or the rows read the bindings.
    func testTheRowsReadTheirTwoGroupsAndTheirTitles() {
        let window = XCUIApplication.launched().openTheWindow()

        XCTAssertEqual(
            window.rowIDs,
            [RowID.gesture(3), RowID.gesture(4), RowID.gesture(5), RowID.tuning, RowID.general]
        )
        XCTAssertEqual(
            window.spokenRows,
            [
                "Three Fingers",
                "Four Fingers",
                "Five Fingers",
                "Tuning",
                "General",
            ]
        )
    }

    func testSelectingARowMovesTheSelectionAndTheTitleTogether() {
        let window = XCUIApplication.launched().openTheWindow()
        XCTAssertEqual(window.title, "Three Fingers")

        window.row(forPage: RowID.gesture(4)).click()

        XCTAssertEqual(window.title, "Four Fingers")
        XCTAssertEqual(window.selectedRowID, RowID.gesture(4))

        window.row(forPage: RowID.tuning).click()

        XCTAssertEqual(window.title, "Tuning")
        XCTAssertEqual(window.selectedRowID, RowID.tuning)

        window.row(forPage: RowID.general).click()

        XCTAssertEqual(window.title, "General")
        XCTAssertEqual(window.selectedRowID, RowID.general)
    }

    /// A split item held to a width can be laid out off the edge, so containment is asserted.
    func testIsTheThicknessItIsPinnedTo() {
        let window = XCUIApplication.launched().openTheWindow()
        let sidebar = window.sidebar.frame
        let frame = window.frame

        XCTAssertEqual(sidebar.width, 215)
        XCTAssertTrue(
            frame.contains(sidebar),
            "the sidebar is at \(sidebar), which is not inside the window at \(frame)"
        )
    }
}
