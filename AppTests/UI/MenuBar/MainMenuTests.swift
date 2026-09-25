import XCTest

/// The app's menu bar, driven on the running app.
@MainActor
final class MainMenuTests: UITestCase {
    /// The two menus the app installs, and what its own one holds. macOS titles the first menu with
    /// the bundle's name.
    func testTheAppsOwnMenusAreInstalledWithAboutAndQuit() {
        // No window opened: `install()` runs at launch, so the menus are already here.
        let app = XCUIApplication.launched()

        XCTAssertEqual(app.menuBarTitles(), [Self.appName, "Window"])

        let titles = app.titles(ofMenu: Self.appName)
        XCTAssertTrue(titles.contains("About \(Self.appName)"), "the app menu reads \(titles)")
        XCTAssertTrue(titles.contains("Quit \(Self.appName)"), "the app menu reads \(titles)")
    }

    /// A key equivalent can only live in a menu, so the Window menu is what makes ⌘W work.
    func testCommandWClosesTheWindow() {
        let app = XCUIApplication.launched()
        app.openTheWindow()

        app.typeKey("w", modifierFlags: .command)

        XCTAssertEqual(app.windows.count, 0)
    }

}

private extension XCUIApplication {
    /// Read without opening: a synthetic click never makes the app frontmost, so no menu bar is
    /// drawn. `MainMenu` builds every item up front, so the whole menu is in the hierarchy from
    /// launch.
    func titles(ofMenu name: String) -> [String] {
        menuBars.firstMatch.menuBarItems[name].menus.firstMatch.menuItems
            .allElementsBoundByIndex.map(\.title)
    }
}
