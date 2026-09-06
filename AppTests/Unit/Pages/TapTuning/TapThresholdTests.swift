import Foundation
import Testing
import struct Recognition.Thresholds

/// What Tap Tuning's four rows read, write and restore. A restore resets only what its surface
/// shows: one that also put Tap speed back would silently discard a setting out of view.
@Suite struct TapThresholdTests {
    @Test func eachReadsItsOwnFieldInWhatTheSliderShows() {
        let shipped = Thresholds()

        #expect(TapThreshold.togetherInterval.displayed(in: shipped) == 80)
        #expect(TapThreshold.durationCap.displayed(in: shipped) == 250)
        #expect(TapThreshold.multiTapInterval.displayed(in: shipped) == 350)
        #expect(TapThreshold.travelCap.displayed(in: shipped) == 3)
    }

    /// Counted, so a field added with no row to set it fails here.
    @Test func everyThresholdFieldIsSetOnTapTuning() {
        #expect(Mirror(reflecting: Thresholds()).children.count == TapThreshold.allCases.count)
    }

    @Test func everyThresholdIsInOneGroupAndOnlyOne() {
        let grouped = TapThreshold.onThePage + TapThreshold.advanced

        #expect(Set(grouped) == Set(TapThreshold.allCases))
        #expect(grouped.count == TapThreshold.allCases.count)
    }

    @Test func writingReadsBackAsTheSameValue() {
        var thresholds = Thresholds()
        for threshold in TapThreshold.allCases {
            threshold.set(123, in: &thresholds)
            #expect(threshold.displayed(in: thresholds) == 123, "\(threshold)")
        }
    }

    @Test func writingOneLeavesTheOtherThreeStanding() {
        var thresholds = Thresholds()
        TapThreshold.togetherInterval.set(100, in: &thresholds)

        #expect(thresholds.togetherInterval == 0.100)
        #expect(thresholds.durationCap == Thresholds().durationCap)
        #expect(thresholds.multiTapInterval == Thresholds().multiTapInterval)
        #expect(thresholds.travelCap == Thresholds().travelCap)
    }

    // MARK: - What a restore covers

    @Test func restoringTheSheetPutsItsThreeBack() {
        var moved = Thresholds()
        moved.togetherInterval = 0.120
        moved.durationCap = 0.500
        moved.travelCap = 5

        TapThreshold.restoreDefaults(TapThreshold.advanced, in: &moved)

        #expect(moved.togetherInterval == Thresholds().togetherInterval)
        #expect(moved.durationCap == Thresholds().durationCap)
        #expect(moved.travelCap == Thresholds().travelCap)
    }

    /// The groups are one type, so only the group passed in keeps a restore inside its view.
    @Test func restoringTheSheetLeavesTapSpeedAlone() {
        var moved = Thresholds()
        moved.multiTapInterval = 0.475
        moved.travelCap = 5

        TapThreshold.restoreDefaults(TapThreshold.advanced, in: &moved)

        #expect(moved.multiTapInterval == 0.475)
        #expect(moved.travelCap == Thresholds().travelCap)
    }

    @Test func restoringThePageLeavesTheSheetsThreeAlone() {
        var moved = Thresholds()
        moved.multiTapInterval = 0.475
        moved.travelCap = 5

        TapThreshold.restoreDefaults(TapThreshold.onThePage, in: &moved)

        #expect(moved.multiTapInterval == Thresholds().multiTapInterval)
        #expect(moved.travelCap == 5)
    }

    @Test func eachGroupIsShippedIndependentlyOfTheOther() {
        var moved = Thresholds()
        moved.travelCap = 5

        #expect(TapThreshold.allAreShipped(TapThreshold.onThePage, in: moved))
        #expect(!TapThreshold.allAreShipped(TapThreshold.advanced, in: moved))
    }

    @Test func aMovedTapSpeedIsEnoughToNotBeShipped() {
        var moved = Thresholds()
        moved.multiTapInterval = 0.475

        #expect(!TapThreshold.allAreShipped(TapThreshold.onThePage, in: moved))
    }

    // MARK: - The scales these four are drawn on

    /// A value off its slider's grid leaves Restore Defaults stranding the knob between two ticks.
    @Test func everyShippedValueLandsOnItsScale() {
        let shipped = Thresholds()
        for threshold in TapThreshold.allCases {
            #expect(threshold.scale.holds(threshold.displayed(in: shipped)), "\(threshold)")
        }
    }

    /// Few enough to read as stops rather than texture; Apple's Double-click speed slider draws
    /// about eleven.
    @Test func noScaleDrawsMoreTicksThanAPersonCanSee() {
        for threshold in TapThreshold.allCases {
            #expect(threshold.scale.steps <= 16, "\(threshold) draws \(threshold.scale.steps)")
        }
    }

    /// Tap speed runs backwards, so the knob's drawn position must land on a tick, not only the
    /// value.
    @Test func aFallingScalesShippedValueLandsOnATickAtBothEndsOfTheReflection() {
        let scale = TapThreshold.multiTapInterval.scale
        let shipped = TapThreshold.multiTapInterval.displayed(in: Thresholds())

        #expect(scale.holds(shipped))
        #expect(scale.holds(scale.position(for: shipped)))
    }

    @Test func aSlowerTapSitsFurtherLeft() {
        let scale = TapThreshold.multiTapInterval.scale

        #expect(scale.position(for: 500) < scale.position(for: 200))
    }
}
