import Foundation
import Testing

/// A slider's travel: what it holds, how many stops it draws, and which way it runs. The scales the
/// app gives its sliders are `ThresholdSliderTests`'.
@Suite struct ScaleTests {
    private static let rising = Scale(0...480, by: 40)
    private static let falling = Scale(75...825, by: 50, running: .falling)

    // MARK: - What a scale holds

    @Test func aValueOnATickIsHeld() {
        #expect(Self.rising.holds(80))
    }

    /// Restore Defaults would strand the knob between two ticks.
    @Test func aValueInsideTheRangeButOffTheGridIsNotHeld() {
        #expect(Self.rising.contains(90))
        #expect(!Self.rising.holds(90))
    }

    @Test func aValueOutsideTheRangeIsNotHeldEvenOnTheGrid() {
        #expect(!Self.rising.contains(520))
        #expect(!Self.rising.holds(520))
    }

    @Test func theStepsAreTheStopsTheSliderDraws() {
        #expect(Self.rising.steps == 12)
    }

    // MARK: - Which way it runs

    @Test func aRisingScaleLeavesAValueWhereItIs() {
        #expect(Self.rising.position(for: 120) == 120)
    }

    @Test func aFallingScalePutsTheLargerValueFurtherLeft() {
        #expect(Self.falling.position(for: 600) < Self.falling.position(for: 150))
    }

    @Test func aFallingScaleSendsEachEndToTheOther() {
        #expect(Self.falling.position(for: 75) == 825)
        #expect(Self.falling.position(for: 825) == 75)
    }

    /// A slider that drifts by a step per drag is what a broken one looks like.
    @Test(arguments: [75.0, 225, 275, 435, 825])
    func aFallingPositionAppliedTwiceReturnsTheOriginalValue(_ value: Double) {
        #expect(abs(Self.falling.position(for: Self.falling.position(for: value)) - value) < 1e-9)
    }

    /// Otherwise dragging a reflected slider would walk the stored value off the grid.
    @Test func aFallingScaleDrawsEveryTickOnATick() {
        for step in 0...Self.falling.steps {
            let value = Self.falling.range.lowerBound + Double(step) * Self.falling.step
            #expect(Self.falling.holds(Self.falling.position(for: value)), "\(value)")
        }
    }
}
