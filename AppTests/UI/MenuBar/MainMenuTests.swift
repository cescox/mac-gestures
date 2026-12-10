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

    /// The app menu is About's one place, and it is there only while the window is open.
    func testAboutShowsTheAppsName() throws {
        let app = XCUIApplication.launched()
        app.openTheWindow()

        // On macOS 15 Intel the app menu keeps no frame after a reopen, with the app in front.
        let appMenu = app.menuBars.menuBarItems[UITestCase.appName]
        guard appMenu.isReady() else {
            throw XCTSkip("the app menu never took a frame to click")
        }
        appMenu.click()
        app.menuBars.menuItems["About \(UITestCase.appName)"].click()

        // Across the app rather than in `windows`, where CI found no About panel.
        XCTAssertTrue(app.text(reading: UITestCase.appName).isThere(), "About showed nothing naming the app")
    }
}
