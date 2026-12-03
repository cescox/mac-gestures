import XCTest

/// The launch that puts a window on screen without anybody asking for one.
@MainActor
final class LaunchTests: UITestCase {
    /// A launch macOS will not let the app work in opens onboarding's permission step alone, then
    /// keeps saying so in the window's banner. Open System Settings is read, never pressed.
    func testALaunchThatCannotWorkAsksForThePermissionAndKeepsSayingSo() {
        let app = XCUIApplication.launched(refusingAccessibility: true)

        let onboarding = app.windows[OnboardingCopy.window]
        XCTAssertTrue(onboarding.isThere(), "nothing came up to say the permission is missing")

        // The menu bar says it too; which line it is belongs to `StatusIconTests`.
        XCTAssertEqual(
            app.statusItems.firstMatch.label, PermissionCopy.spokenStatusItem,
            "the menu bar says nothing about an app that cannot work"
        )

        XCTAssertTrue(onboarding.staticTexts[PermissionCopy.trouble].isThere())
        XCTAssertTrue(
            onboarding.buttons[OnboardingCopy.openSystemSettings].exists, "onboarding offers no remedy")

        onboarding.buttons[OnboardingCopy.setUpLater].click()
        XCTAssertTrue(onboarding.isGone(), "Set Up Later left a lone permission step up")

        let window = app.openTheWindow()
        XCTAssertTrue(window.staticTexts[PermissionCopy.trouble].isThere())
        XCTAssertTrue(window.buttons[PermissionCopy.remedy].exists, "the banner offers no remedy")
    }
}
