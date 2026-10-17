import Foundation
import Recognition
import Testing

/// What a person set for how touches are judged, and the thresholds that makes in force.
@Suite struct RecognitionSettingsTests {
    @Test func whatShipsIsWhatTheEngineShipsWith() {
        #expect(RecognitionSettings().thresholds == Thresholds())
    }

    @Test func everyValueSetIsInForceWhileItsSwitchIsOn() {
        var settings = RecognitionSettings()
        settings.togetherInterval = 0.1
        settings.tapWindow = 0.3
        settings.drift = 4
        settings.isMultiTapOn = true
        settings.multiTapInterval = 0.5
        settings.isPalmGuardOn = true
        settings.palmGuardWidth = 5

        let thresholds = settings.thresholds

        #expect(thresholds.togetherInterval == 0.1)
        #expect(thresholds.tapWindow == 0.3)
        #expect(thresholds.drift == 4)
        #expect(thresholds.multiTapInterval == 0.5)
        #expect(thresholds.palmGuard == PalmGuard(width: 5))
    }

    /// A switch that is off leaves its limit out of the thresholds, and keeps the value under it.
    @Test func aSwitchThatIsOffLeavesItsValueOutAndKeepsIt() {
        var settings = RecognitionSettings()
        settings.multiTapInterval = 0.5
        settings.palmGuardWidth = 5

        settings.isMultiTapOn = false
        settings.isPalmGuardOn = false

        #expect(settings.thresholds.multiTapInterval == nil)
        #expect(settings.thresholds.palmGuard == nil)
        #expect(settings.multiTapInterval == 0.5)
        #expect(settings.palmGuardWidth == 5)
    }
}
