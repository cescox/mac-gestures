import XCTest

/// Onboarding's first-gesture step, which offers the whole list of actions.
@MainActor
final class FirstGestureStepTests: UITestCase {
    /// An entry that asks for more opens the gesture's sheet over onboarding, and Cancel there
    /// leaves the pick as it was. Done is never pressed: it would bind the tap in the installed
    /// app's preferences.
    func testAnEntryThatAsksForMoreOpensTheSheetAndCancelKeepsThePick() {
        let app = XCUIApplication.launched(hasFinishedOnboarding: false, refusingAccessibility: true)
        let onboarding = app.windows[OnboardingCopy.window]
        XCTAssertTrue(onboarding.isThere(), "a first launch showed no onboarding")
        onboarding.buttons[OnboardingCopy.getStarted].click()
        onboarding.buttons[OnboardingCopy.notNow].click()
        XCTAssertTrue(onboarding.staticTexts[OnboardingCopy.firstGestureTitle].isThere())

        let picker = onboarding.popUpButtons[OnboardingCopy.action]
        XCTAssertTrue(picker.isReady(), "the step has no pop-up VoiceOver calls Action")
        XCTAssertEqual(picker.value as? String, ActionCopy.middleClick, "the step does not start on Middle Click")

        picker.click()
        app.menuItems[MappingSheetCopy.keyCombination].click()
        let sheet = onboarding.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "asking for keys opened no sheet over onboarding")
        sheet.buttons[MappingSheetCopy.cancel].click()
        XCTAssertTrue(sheet.isGone(), "Cancel left the sheet up")
        XCTAssertEqual(picker.value as? String, ActionCopy.middleClick, "Cancel did not return to the pick before")
    }
}
