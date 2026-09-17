import Foundation
import Testing
import struct Recognition.Thresholds

@Suite struct TapSwitchTests {
    @Test func theSwitchReadsAndWritesThePalmGuard() {
        var thresholds = Thresholds()
        #expect(!TapSwitch.palmGuard.isOn(in: thresholds))

        TapSwitch.palmGuard.set(true, in: &thresholds)

        #expect(thresholds.isPalmGuardOn)
        #expect(TapSwitch.palmGuard.isOn(in: thresholds))
    }

    @Test func theSwitchReadsAndWritesMultipleTaps() {
        var thresholds = Thresholds()
        #expect(TapSwitch.multiTap.isOn(in: thresholds))

        TapSwitch.multiTap.set(false, in: &thresholds)

        #expect(!thresholds.isMultiTapOn)
        #expect(!TapSwitch.multiTap.isOn(in: thresholds))
    }

    @Test func writingOneLeavesTheOtherStanding() {
        var thresholds = Thresholds()
        TapSwitch.multiTap.set(false, in: &thresholds)

        #expect(thresholds.isPalmGuardOn == Thresholds().isPalmGuardOn)
    }
}
