import Foundation
import Testing
import struct Recognition.Thresholds

/// What each of Tap Tuning's two surfaces restores, and what greys its button out. A restore
/// resets only what its surface shows; one that also put Tap speed back would silently discard
/// a setting from a view the person is not looking at.
@Suite struct ThresholdGroupTests {
    @Test func everyThresholdIsInOneGroupAndOnlyOne() {
        let sliders = ThresholdGroup.onThePage.sliders + ThresholdGroup.advanced.sliders
        let switches = ThresholdGroup.onThePage.switches + ThresholdGroup.advanced.switches

        #expect(Set(sliders) == Set(TapThreshold.allCases))
        #expect(sliders.count == TapThreshold.allCases.count)
        #expect(Set(switches) == Set(TapSwitch.allCases))
        #expect(switches.count == TapSwitch.allCases.count)
    }

    @Test func restoringTheSheetPutsItsFourBack() {
        var moved = Thresholds()
        moved.togetherInterval = 0.120
        moved.durationCap = 0.500
        moved.travelCap = 5
        moved.palmGuardWidth = 4

        ThresholdGroup.advanced.restoreDefaults(in: &moved)

        #expect(moved.togetherInterval == Thresholds().togetherInterval)
        #expect(moved.durationCap == Thresholds().durationCap)
        #expect(moved.travelCap == Thresholds().travelCap)
        #expect(moved.palmGuardWidth == Thresholds().palmGuardWidth)
    }

    /// The groups are one type, so only the group passed in keeps a restore inside its view.
    @Test func restoringTheSheetLeavesThePageAlone() {
        var moved = Thresholds()
        moved.isMultiTapOn = false
        moved.multiTapInterval = 0.475
        moved.isPalmGuardOn = true
        moved.travelCap = 5

        ThresholdGroup.advanced.restoreDefaults(in: &moved)

        #expect(!moved.isMultiTapOn)
        #expect(moved.multiTapInterval == 0.475)
        #expect(moved.isPalmGuardOn)
        #expect(moved.travelCap == Thresholds().travelCap)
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
        moved.travelCap = 5
        moved.palmGuardWidth = 4

        ThresholdGroup.onThePage.restoreDefaults(in: &moved)

        #expect(moved.multiTapInterval == Thresholds().multiTapInterval)
        #expect(moved.travelCap == 5)
        #expect(moved.palmGuardWidth == 4)
    }

    @Test func eachGroupIsShippedIndependentlyOfTheOther() {
        var moved = Thresholds()
        moved.travelCap = 5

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
