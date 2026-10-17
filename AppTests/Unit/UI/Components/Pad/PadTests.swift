import Foundation
import Testing

@Suite @MainActor struct PadTests {
    /// A dot still arriving as it begins to die makes a refused tap unreadable. Tap length is a
    /// slider and the fade is not, so this checks against the shortest window the slider allows.
    @Test func aDotFinishesArrivingInsideTheShortestTapWindow() {
        let shortest = ThresholdSlider.tapWindow.scale.range.lowerBound / 1000

        #expect(Pad.arrival <= shortest)
    }
}
