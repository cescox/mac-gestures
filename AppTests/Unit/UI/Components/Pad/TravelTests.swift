import Foundation
import Testing

@Suite @MainActor struct TravelTests {
    /// The tail's length is `speed` and the position is `along`; the tail can never disagree with
    /// the motion only if one is the derivative of the other.
    @Test func theTailIsTheSlopeOfTheSlide() {
        let step = 1e-4, along = Pad.Travel.along
        for time in stride(from: 0.01, through: 0.99, by: 0.01) {
            let slope = (along(time + step) - along(time - step)) / (2 * step)
            let peakSlope = (along(0.5 + step) - along(0.5 - step)) / (2 * step)
            #expect(abs(slope / peakSlope - Pad.Travel.speed(time)) < 1e-3)
        }
    }

    @Test func theSlideRunsFromStartToEndWithoutReversing() {
        #expect(Pad.Travel.along(0) == 0)
        #expect(abs(Pad.Travel.along(1) - 1) < 1e-12)
        for time in stride(from: 0.0, through: 1.0, by: 0.01) {
            #expect(Pad.Travel.speed(time) >= 0)
        }
    }
}
