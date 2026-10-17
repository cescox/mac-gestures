import XCTest

/// The app's menu bar, driven on the running app.
@MainActor
final class MainMenuTests: UITestCase {
    /// A key equivalent can only live in a menu, so the Window menu is what makes ⌘W work.
    func testCommandWClosesTheWindow() {
        let app = XCUIApplication.launched()
        app.openTheWindow()

        app.typeKey("w", modifierFlags: .command)

        XCTAssertEqual(app.windows.count, 0)
    }

    /// SwiftUI rebuilds the menu bar when a sheet opens, and a bar installed over its own lost
    /// Edit.
    func testTheEditMenuOutlivesASheet() {
        let app = XCUIApplication.launched()
        let window = app.openTheWindow()
        window.row(forPage: RowID.gesture(3)).click()

        window.buttons["Swipe Down"].firstMatch.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        XCTAssertTrue(app.menuBars.menuBarItems["Edit"].exists, "no Edit menu while the sheet is up")
        sheet.buttons[MappingSheetCopy.cancel].click()

        XCTAssertTrue(app.menuBars.menuBarItems["Edit"].exists, "no Edit menu after the sheet")
    }
}
