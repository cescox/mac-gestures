import XCTest

@MainActor
final class SidebarTests: UITestCase {
    /// Each row reads as one line: a gesture says its empty state after its title, a utility its
    /// title alone. Needs a machine with nothing bound, or the rows read the bindings.
    func testTheRowsReadTheirTwoGroupsAndTheirEmptyState() {
        let window = XCUIApplication.launched().openSettings()

        XCTAssertEqual(
            window.rowIDs,
            [RowID.gesture(3), RowID.gesture(4), RowID.gesture(5), RowID.tuning, RowID.general]
        )
        XCTAssertEqual(
            window.rowAnnouncements,
            [
                "Three Fingers, No actions set",
                "Four Fingers, No actions set",
                "Five Fingers, No actions set",
                "Tuning",
                "General",
            ]
        )
    }

    func testSelectingARowMovesTheSelectionAndTheTitleTogether() {
        let window = XCUIApplication.launched().openSettings()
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
        let window = XCUIApplication.launched().openSettings()
        let sidebar = window.sidebar.frame
        let frame = window.frame

        XCTAssertEqual(sidebar.width, 215)
        XCTAssertTrue(
            frame.contains(sidebar),
            "the sidebar is at \(sidebar), which is not inside the window at \(frame)"
        )
    }
}
