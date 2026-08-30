import Foundation
import Testing

/// How the pad turns a countdown into a colour. Nothing animates: the curve is read afresh from the
/// time left.
@Suite struct PadTests {
    /// Half the fade runs before a tap closes and half after, so the dot is midway to grey as taps
    /// stop being accepted.
    @Test func theLightFadesThroughTheCloseRatherThanAtIt() {
        let half = Pad.membershipFades / 2

        #expect(Pad.dimming(half * 2) == 1)
        #expect(Pad.dimming(half) == 1)
        #expect(abs(Pad.dimming(0) - 0.5) < 0.001)
        #expect(Pad.dimming(-half) == 0)
        #expect(Pad.dimming(-half * 2) == 0)
    }

    /// A dot still arriving as it begins to die makes a refused tap unreadable. Tap length is a
    /// slider and the fade is not, so this checks against the shortest window the slider allows.
    @Test func aDotFinishesArrivingInsideTheShortestTapWindow() {
        let shortest = TapThreshold.durationCap.scale.range.lowerBound / 1000

        #expect(Pad.fadeIn <= shortest)
    }

    @Test func theLightFallsSmoothlyRatherThanSwitching() {
        let half = Pad.membershipFades / 2
        let steps = stride(from: half, through: -half, by: -half / 10).map { Pad.dimming($0) }

        for (earlier, later) in zip(steps, steps.dropFirst()) {
            #expect(later < earlier, "the light did not fall: \(earlier) then \(later)")
        }
    }
}
