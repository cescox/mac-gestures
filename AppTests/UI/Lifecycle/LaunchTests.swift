import XCTest

/// The launch that puts a window on screen without anybody asking for one.
@MainActor
final class LaunchTests: UITestCase {
    /// A launch macOS will not let the app work in opens the window, says so on onboarding's
    /// permission step, then in the banner. Open System Settings is read, never pressed.
    func testALaunchThatCannotWorkOpensTheWindowAndKeepsSayingSo() {
        let app = XCUIApplication.launched(refusingAccessibility: true)

        let window = app.windows.firstMatch
        XCTAssertTrue(window.isThere(), "a launch that cannot work put no window on screen")

        // The menu bar says it too; which line it is belongs to `StatusIconTests`.
        XCTAssertEqual(
            app.statusItems.firstMatch.label, PermissionCopy.spokenStatusItem,
            "the menu bar says nothing about an app that cannot work"
        )

        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "nothing came up to say the permission is missing")
        XCTAssertTrue(sheet.staticTexts[PermissionCopy.trouble].isThere())
        XCTAssertTrue(sheet.buttons[OnboardingCopy.openSystemSettings].exists, "onboarding offers no remedy")

        sheet.buttons[OnboardingCopy.setUpLater].click()
        XCTAssertFalse(sheet.isThere(within: 1), "Set Up Later left a lone permission step up")

        XCTAssertTrue(window.staticTexts[PermissionCopy.trouble].isThere())
        XCTAssertTrue(window.buttons[PermissionCopy.remedy].exists, "the banner offers no remedy")
    }
}
