import XCTest

@MainActor
final class SidebarTests: UITestCase {
    /// Everything the rows say, off one opened window: the launch is the cost, so the claims share
    /// it. Every gesture reads its empty state, as no action exists to bind; a utility has no
    /// second line.
    func testTheRowsReadTheirTwoGroupsAndTheirEmptyState() {
        let window = XCUIApplication.launched().openSettings()
        let rows = window.allRows
        let titles = rows.map(\.rowTitle)

        XCTAssertEqual(titles, ["Three Fingers", "Four Fingers", "Five Fingers", "Tap Tuning", "General"])

        for title in ["Three Fingers", "Four Fingers", "Five Fingers"] {
            guard let row = zip(titles, rows).first(where: { $0.0 == title })?.1 else {
                XCTFail("no row reads \(title) — the sidebar reads \(titles)")
                continue
            }
            XCTAssertEqual(row.rowDetail, "No actions set", "\(title) reads \"\(row.rowDetail)\"")
        }

        guard let general = zip(titles, rows).first(where: { $0.0 == "General" })?.1 else {
            return XCTFail("no General row — the sidebar reads \(titles)")
        }
        XCTAssertEqual(general.rowDetail, "", "General carries a second line")
    }

    /// Selecting a row moves the selection and the window's title together. Across the groups,
    /// since a selection surviving in the other group would look right in whichever the eye landed
    /// on first.
    func testSelectingARowMovesTheSelectionAndTheTitleTogether() {
        let window = XCUIApplication.launched().openSettings()
        XCTAssertEqual(window.title, "Tap Tuning")

        window.staticTexts["Four Fingers"].click()

        XCTAssertEqual(window.title, "Four Fingers")
        XCTAssertEqual(window.selectedRow, "Four Fingers")

        window.staticTexts["General"].click()

        XCTAssertEqual(window.title, "General")
        XCTAssertEqual(window.selectedRow, "General")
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
