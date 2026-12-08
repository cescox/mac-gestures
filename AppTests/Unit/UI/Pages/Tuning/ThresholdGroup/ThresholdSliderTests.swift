import Foundation
import Testing

/// What Tuning's five sliders read and write, and their scales. Restore scope is
/// `ThresholdGroupTests`; the switches are `ThresholdSwitchTests`.
@Suite struct ThresholdSliderTests {
    @Test func eachReadsItsOwnFieldInWhatTheSliderShows() {
        let shipped = RecognitionSettings()

        #expect(ThresholdSlider.togetherInterval.displayed(in: shipped) == 80)
        #expect(ThresholdSlider.tapWindow.displayed(in: shipped) == 250)
        #expect(ThresholdSlider.multiTapInterval.displayed(in: shipped) == 350)
        #expect(ThresholdSlider.drift.displayed(in: shipped) == 3)
        #expect(ThresholdSlider.palmGuardWidth.displayed(in: shipped) == 7)
    }

    /// A value the engine reads and nobody sets belongs to the engine, and one saying what the
    /// product offers belongs to `OfferedGestures`. Counted rather than named, so a field added
    /// with no row to set it fails here.
    @Test func everyRecognitionSettingIsSetOnTuning() {
        #expect(Mirror(reflecting: RecognitionSettings()).children.count
            == ThresholdSlider.allCases.count + ThresholdSwitch.allCases.count)
    }

    @Test func writingReadsBackAsTheSameValue() {
        var settings = RecognitionSettings()
        for threshold in ThresholdSlider.allCases {
            threshold.set(123, in: &settings)
            #expect(threshold.displayed(in: settings) == 123, "\(threshold)")
        }
    }

    @Test func writingOneLeavesTheOthersStanding() {
        var settings = RecognitionSettings()
        ThresholdSlider.togetherInterval.set(100, in: &settings)

        #expect(settings.togetherInterval == 0.100)
        #expect(settings.tapWindow == RecognitionSettings().tapWindow)
        #expect(settings.multiTapInterval == RecognitionSettings().multiTapInterval)
        #expect(settings.drift == RecognitionSettings().drift)
        #expect(settings.palmGuardWidth == RecognitionSettings().palmGuardWidth)
        #expect(settings.isPalmGuardOn == RecognitionSettings().isPalmGuardOn)
        #expect(settings.isMultiTapOn == RecognitionSettings().isMultiTapOn)
    }

    // MARK: - Which are in force

    @Test func theWidthIsInForceOnlyWhileTheGuardIsOn() {
        var settings = RecognitionSettings()
        #expect(!ThresholdSlider.palmGuardWidth.isInForce(in: settings))

        settings.isPalmGuardOn = true
        #expect(ThresholdSlider.palmGuardWidth.isInForce(in: settings))

        settings.isPalmGuardOn = false
        for threshold in ThresholdSlider.allCases where threshold != .palmGuardWidth {
            #expect(threshold.isInForce(in: settings), "\(threshold)")
        }
    }

    /// A greyed slider says which switch it waits for, in that switch's own words.
    @Test func aSliderOutOfForceNamesTheSwitchItWaitsFor() {
        var settings = RecognitionSettings()
        settings.isPalmGuardOn = false

        #expect(ThresholdSlider.palmGuardWidth.caption(in: settings) == "Used while Ignore palm brushes is on.")

        settings.isPalmGuardOn = true
        #expect(ThresholdSlider.palmGuardWidth.caption(in: settings) == ThresholdSlider.palmGuardWidth.caption)
    }

    @Test func tapSpeedIsInForceOnlyWhileMultipleTapsAreOn() {
        var settings = RecognitionSettings()
        settings.isPalmGuardOn = true
        #expect(ThresholdSlider.multiTapInterval.isInForce(in: settings))

        settings.isMultiTapOn = false
        #expect(!ThresholdSlider.multiTapInterval.isInForce(in: settings))
        for threshold in ThresholdSlider.allCases where threshold != .multiTapInterval {
            #expect(threshold.isInForce(in: settings), "\(threshold)")
        }
    }

    // MARK: - The scales these five are drawn on

    /// Otherwise Restore Defaults strands the knob between two ticks, which no visual check would
    /// notice.
    @Test func everyShippedValueLandsOnItsScale() {
        let shipped = RecognitionSettings()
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
        let shipped = ThresholdSlider.multiTapInterval.displayed(in: RecognitionSettings())

        #expect(scale.holds(shipped))
        #expect(scale.holds(scale.position(for: shipped)))
    }

    @Test func aSlowerTapSitsFurtherLeft() {
        let scale = ThresholdSlider.multiTapInterval.scale

        #expect(scale.position(for: 500) < scale.position(for: 200))
    }
}
