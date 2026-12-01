import XCTest

/// What a build without the debug tools can show, so CI runs it against the download itself, as
/// unzipped and as Homebrew installs it, on every macOS it supports.
@MainActor
final class DownloadTests: UITestCase {
    func testItLaunchesIntoTheMenuBarAndOpensItsWindowFromThere() {
        let app = XCUIApplication.launched()

        app.openTheWindowFromTheStatusMenu()
    }
}
