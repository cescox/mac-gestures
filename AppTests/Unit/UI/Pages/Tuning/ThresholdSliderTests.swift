import Foundation
import Testing
import struct Recognition.Thresholds

/// What Tuning's five sliders read and write, and their scales. Restore scope is
/// `ThresholdGroupTests`; the switches are `ThresholdSwitchTests`.
@Suite struct ThresholdSliderTests {
    @Test func eachReadsItsOwnFieldInWhatTheSliderShows() {
        let shipped = Thresholds()

        #expect(ThresholdSlider.togetherInterval.displayed(in: shipped) == 80)
        #expect(ThresholdSlider.tapWindow.displayed(in: shipped) == 250)
        #expect(ThresholdSlider.multiTapInterval.displayed(in: shipped) == 350)
        #expect(ThresholdSlider.drift.displayed(in: shipped) == 3)
        #expect(ThresholdSlider.palmGuardWidth.displayed(in: shipped) == 7)
    }

    /// Counted, so a field added with no row to set it fails here.
    @Test func everyThresholdFieldIsSetOnTuning() {
        #expect(Mirror(reflecting: Thresholds()).children.count
            == ThresholdSlider.allCases.count + ThresholdSwitch.allCases.count)
    }

    @Test func writingReadsBackAsTheSameValue() {
        var thresholds = Thresholds()
        for threshold in ThresholdSlider.allCases {
            threshold.set(123, in: &thresholds)
            #expect(threshold.displayed(in: thresholds) == 123, "\(threshold)")
        }
    }

    @Test func writingOneLeavesTheOthersStanding() {
        var thresholds = Thresholds()
        ThresholdSlider.togetherInterval.set(100, in: &thresholds)

        #expect(thresholds.togetherInterval == 0.100)
        #expect(thresholds.tapWindow == Thresholds().tapWindow)
        #expect(thresholds.multiTapInterval == Thresholds().multiTapInterval)
        #expect(thresholds.drift == Thresholds().drift)
        #expect(thresholds.palmGuardWidth == Thresholds().palmGuardWidth)
        #expect(thresholds.isPalmGuardOn == Thresholds().isPalmGuardOn)
        #expect(thresholds.isMultiTapOn == Thresholds().isMultiTapOn)
    }

    // MARK: - Which are in force

    @Test func theWidthIsInForceOnlyWhileTheGuardIsOn() {
        var thresholds = Thresholds()
        #expect(!ThresholdSlider.palmGuardWidth.isInForce(in: thresholds))

        thresholds.isPalmGuardOn = true
        #expect(ThresholdSlider.palmGuardWidth.isInForce(in: thresholds))

        thresholds.isPalmGuardOn = false
        for threshold in ThresholdSlider.allCases where threshold != .palmGuardWidth {
            #expect(threshold.isInForce(in: thresholds), "\(threshold)")
        }
    }

    @Test func tapSpeedIsInForceOnlyWhileMultipleTapsAreOn() {
        var thresholds = Thresholds()
        thresholds.isPalmGuardOn = true
        #expect(ThresholdSlider.multiTapInterval.isInForce(in: thresholds))

        thresholds.isMultiTapOn = false
        #expect(!ThresholdSlider.multiTapInterval.isInForce(in: thresholds))
        for threshold in ThresholdSlider.allCases where threshold != .multiTapInterval {
            #expect(threshold.isInForce(in: thresholds), "\(threshold)")
        }
    }

    // MARK: - The scales these five are drawn on

    /// Otherwise Restore Defaults strands the knob between two ticks, which no visual check would
    /// notice.
    @Test func everyShippedValueLandsOnItsScale() {
        let shipped = Thresholds()
        for threshold in ThresholdSlider.allCases {
            #expect(threshold.scale.holds(threshold.displayed(in: shipped)), "\(threshold)")
        }
    }

    /// Few enough to read as stops rather than texture; Apple's Double-click speed slider draws
    /// about eleven.
    @Test func noScaleDrawsMoreTicksThanAPersonCanSee() {
        for threshold in ThresholdSlider.allCases {
            #expect(threshold.scale.steps <= 16, "\(threshold) draws \(threshold.scale.steps)")
        }
    }

    /// Tap speed runs backwards, so the knob's drawn position must land on a tick, not only the
    /// value.
    @Test func aFallingScalesShippedValueLandsOnATickAtBothEndsOfTheReflection() {
        let scale = ThresholdSlider.multiTapInterval.scale
        let shipped = ThresholdSlider.multiTapInterval.displayed(in: Thresholds())

        #expect(scale.holds(shipped))
        #expect(scale.holds(scale.position(for: shipped)))
    }

    @Test func aSlowerTapSitsFurtherLeft() {
        let scale = ThresholdSlider.multiTapInterval.scale

        #expect(scale.position(for: 500) < scale.position(for: 200))
    }
}
