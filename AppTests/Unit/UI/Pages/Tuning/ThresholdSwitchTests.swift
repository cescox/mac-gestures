import Foundation
import Testing
import struct Recognition.Thresholds

@Suite struct ThresholdSwitchTests {
    @Test func theSwitchReadsAndWritesThePalmGuard() {
        var thresholds = Thresholds()
        #expect(!ThresholdSwitch.palmGuard.isOn(in: thresholds))

        ThresholdSwitch.palmGuard.set(true, in: &thresholds)

        #expect(thresholds.isPalmGuardOn)
        #expect(ThresholdSwitch.palmGuard.isOn(in: thresholds))
    }

    @Test func theSwitchReadsAndWritesMultipleTaps() {
        var thresholds = Thresholds()
        #expect(ThresholdSwitch.multiTap.isOn(in: thresholds))

        ThresholdSwitch.multiTap.set(false, in: &thresholds)

        #expect(!thresholds.isMultiTapOn)
        #expect(!ThresholdSwitch.multiTap.isOn(in: thresholds))
    }

    @Test func writingOneLeavesTheOtherStanding() {
        var thresholds = Thresholds()
        ThresholdSwitch.multiTap.set(false, in: &thresholds)

        #expect(thresholds.isPalmGuardOn == Thresholds().isPalmGuardOn)
    }
}
