import Foundation
import Testing

/// What each of Tuning's two places restores, and what greys its button out. The two groups are one
/// type, so a restore's scope is a value passed in, pinned in both directions: a restore that also
/// put Tap speed back would silently discard a setting from a view the person is not looking at.
@Suite struct ThresholdGroupTests {
    @Test func everyThresholdIsInOneGroupAndOnlyOne() {
        let sliders = ThresholdGroup.onThePage.sliders + ThresholdGroup.advanced.sliders
        let switches = ThresholdGroup.onThePage.switches + ThresholdGroup.advanced.switches

        #expect(Set(sliders) == Set(ThresholdSlider.allCases))
        #expect(sliders.count == ThresholdSlider.allCases.count)
        #expect(Set(switches) == Set(ThresholdSwitch.allCases))
        #expect(switches.count == ThresholdSwitch.allCases.count)
    }

    @Test func whatAGroupRestoresIsWhatItsBoxesDraw() {
        let page = ThresholdGroup.onThePage
        #expect(page.boxes.map(\.entries) == [
            [.switch(.multiTap), .slider(.multiTapInterval)],
            [.switch(.palmGuard)],
        ])
        #expect(page.sliders == [.multiTapInterval])
        #expect(page.switches == [.multiTap, .palmGuard])

        let sheet = ThresholdGroup.advanced
        #expect(sheet.sliders == [.tapWindow, .togetherInterval, .drift, .palmGuardWidth])
        #expect(sheet.switches.isEmpty)
    }

    @Test func restoringTheSheetPutsItsFourBack() {
        var moved = RecognitionSettings()
        moved.togetherInterval = 0.120
        moved.tapWindow = 0.500
        moved.drift = 5
        moved.palmGuardWidth = 4

        ThresholdGroup.advanced.restoreDefaults(in: &moved)

        #expect(moved.togetherInterval == RecognitionSettings().togetherInterval)
        #expect(moved.tapWindow == RecognitionSettings().tapWindow)
        #expect(moved.drift == RecognitionSettings().drift)
        #expect(moved.palmGuardWidth == RecognitionSettings().palmGuardWidth)
    }

    @Test func restoringTheSheetLeavesThePageAlone() {
        var moved = RecognitionSettings()
        moved.isMultiTapOn = false
        moved.multiTapInterval = 0.475
        moved.isPalmGuardOn = false
        moved.drift = 5

        ThresholdGroup.advanced.restoreDefaults(in: &moved)

        #expect(!moved.isMultiTapOn)
        #expect(moved.multiTapInterval == 0.475)
        #expect(!moved.isPalmGuardOn)
        #expect(moved.drift == RecognitionSettings().drift)
    }

    @Test func restoringThePagePutsTapSpeedAndBothSwitchesBack() {
        var moved = RecognitionSettings()
        moved.isMultiTapOn = false
        moved.multiTapInterval = 0.475
        moved.isPalmGuardOn = false

        ThresholdGroup.onThePage.restoreDefaults(in: &moved)

        #expect(moved.isMultiTapOn)
        #expect(moved.multiTapInterval == RecognitionSettings().multiTapInterval)
        #expect(moved.isPalmGuardOn)
    }

    /// Switching the guard back on returns the guard a person had, not the shipped one.
    @Test func restoringThePageLeavesTheSheetsFourAlone() {
        var moved = RecognitionSettings()
        moved.multiTapInterval = 0.475
        moved.drift = 5
        moved.palmGuardWidth = 4

        ThresholdGroup.onThePage.restoreDefaults(in: &moved)

        #expect(moved.multiTapInterval == RecognitionSettings().multiTapInterval)
        #expect(moved.drift == 5)
        #expect(moved.palmGuardWidth == 4)
    }

    @Test func eachGroupIsShippedIndependentlyOfTheOther() {
        var moved = RecognitionSettings()
        moved.drift = 5

        #expect(ThresholdGroup.onThePage.allAreShipped(in: moved))
        #expect(!ThresholdGroup.advanced.allAreShipped(in: moved))
    }

    @Test func aMovedTapSpeedIsEnoughToNotBeShipped() {
        var moved = RecognitionSettings()
        moved.multiTapInterval = 0.475

        #expect(!ThresholdGroup.onThePage.allAreShipped(in: moved))
    }

    @Test func aSwitchedOffGuardIsEnoughToNotBeShipped() {
        var moved = RecognitionSettings()
        moved.isPalmGuardOn = false

        #expect(!ThresholdGroup.onThePage.allAreShipped(in: moved))
        #expect(ThresholdGroup.advanced.allAreShipped(in: moved))
    }

    @Test func switchedOffMultipleTapsAreEnoughToNotBeShipped() {
        var moved = RecognitionSettings()
        moved.isMultiTapOn = false

        #expect(!ThresholdGroup.onThePage.allAreShipped(in: moved))
        #expect(ThresholdGroup.advanced.allAreShipped(in: moved))
    }
}
