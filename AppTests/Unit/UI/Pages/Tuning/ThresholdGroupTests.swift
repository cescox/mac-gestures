import Foundation
import Testing
import struct Recognition.Thresholds

/// What each of Tuning's two surfaces restores, and what greys its button out. A restore resets
/// only what its surface shows; one that also put Tap speed back would silently discard a
/// setting from a view the person is not looking at.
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
        var moved = Thresholds()
        moved.togetherInterval = 0.120
        moved.tapWindow = 0.500
        moved.drift = 5
        moved.palmGuardWidth = 4

        ThresholdGroup.advanced.restoreDefaults(in: &moved)

        #expect(moved.togetherInterval == Thresholds().togetherInterval)
        #expect(moved.tapWindow == Thresholds().tapWindow)
        #expect(moved.drift == Thresholds().drift)
        #expect(moved.palmGuardWidth == Thresholds().palmGuardWidth)
    }

    /// The groups are one type, so only the group passed in keeps a restore inside its view.
    @Test func restoringTheSheetLeavesThePageAlone() {
        var moved = Thresholds()
        moved.isMultiTapOn = false
        moved.multiTapInterval = 0.475
        moved.isPalmGuardOn = true
        moved.drift = 5

        ThresholdGroup.advanced.restoreDefaults(in: &moved)

        #expect(!moved.isMultiTapOn)
        #expect(moved.multiTapInterval == 0.475)
        #expect(moved.isPalmGuardOn)
        #expect(moved.drift == Thresholds().drift)
    }

    @Test func restoringThePagePutsTapSpeedAndBothSwitchesBack() {
        var moved = Thresholds()
        moved.isMultiTapOn = false
        moved.multiTapInterval = 0.475
        moved.isPalmGuardOn = true

        ThresholdGroup.onThePage.restoreDefaults(in: &moved)

        #expect(moved.isMultiTapOn)
        #expect(moved.multiTapInterval == Thresholds().multiTapInterval)
        #expect(!moved.isPalmGuardOn)
    }

    /// Switching the guard back on returns the guard a person had, not the shipped one.
    @Test func restoringThePageLeavesTheSheetsFourAlone() {
        var moved = Thresholds()
        moved.multiTapInterval = 0.475
        moved.drift = 5
        moved.palmGuardWidth = 4

        ThresholdGroup.onThePage.restoreDefaults(in: &moved)

        #expect(moved.multiTapInterval == Thresholds().multiTapInterval)
        #expect(moved.drift == 5)
        #expect(moved.palmGuardWidth == 4)
    }

    @Test func eachGroupIsShippedIndependentlyOfTheOther() {
        var moved = Thresholds()
        moved.drift = 5

        #expect(ThresholdGroup.onThePage.allAreShipped(in: moved))
        #expect(!ThresholdGroup.advanced.allAreShipped(in: moved))
    }

    @Test func aMovedTapSpeedIsEnoughToNotBeShipped() {
        var moved = Thresholds()
        moved.multiTapInterval = 0.475

        #expect(!ThresholdGroup.onThePage.allAreShipped(in: moved))
    }

    @Test func aSwitchedOnGuardIsEnoughToNotBeShipped() {
        var moved = Thresholds()
        moved.isPalmGuardOn = true

        #expect(!ThresholdGroup.onThePage.allAreShipped(in: moved))
        #expect(ThresholdGroup.advanced.allAreShipped(in: moved))
    }

    @Test func switchedOffMultipleTapsAreEnoughToNotBeShipped() {
        var moved = Thresholds()
        moved.isMultiTapOn = false

        #expect(!ThresholdGroup.onThePage.allAreShipped(in: moved))
        #expect(ThresholdGroup.advanced.allAreShipped(in: moved))
    }
}
