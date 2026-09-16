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
}
