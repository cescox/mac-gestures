import Foundation
import Testing

/// What Tuning's two switches read and write. Counted against `RecognitionSettings`' fields in
/// `ThresholdSliderTests`.
@Suite struct ThresholdSwitchTests {
    @Test func theSwitchReadsAndWritesThePalmGuard() {
        var settings = RecognitionSettings()
        #expect(ThresholdSwitch.palmGuard.isOn(in: settings))

        ThresholdSwitch.palmGuard.set(false, in: &settings)

        #expect(!settings.isPalmGuardOn)
        #expect(!ThresholdSwitch.palmGuard.isOn(in: settings))
    }

    @Test func theSwitchReadsAndWritesMultipleTaps() {
        var settings = RecognitionSettings()
        #expect(ThresholdSwitch.multiTap.isOn(in: settings))

        ThresholdSwitch.multiTap.set(false, in: &settings)

        #expect(!settings.isMultiTapOn)
        #expect(!ThresholdSwitch.multiTap.isOn(in: settings))
    }

    @Test func writingOneLeavesTheOtherStanding() {
        var settings = RecognitionSettings()
        ThresholdSwitch.multiTap.set(false, in: &settings)

        #expect(settings.isPalmGuardOn == RecognitionSettings().isPalmGuardOn)
    }
}
