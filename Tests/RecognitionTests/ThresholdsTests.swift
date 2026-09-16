import Testing

import Recognition

/// The guard as the thresholds present it: the width while the switch is on, none while it is off.
@Suite struct ThresholdsTests {
    @Test func theGuardIsTheWidthWhileOnAndNoneWhileOff() {
        var thresholds = Thresholds()
        thresholds.palmGuardWidth = 9

        thresholds.isPalmGuardOn = true
        #expect(thresholds.palmGuard == PalmGuard(width: 9))

        thresholds.isPalmGuardOn = false
        #expect(thresholds.palmGuard == nil)
    }
}
