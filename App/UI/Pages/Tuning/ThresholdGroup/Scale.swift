import Foundation

/// A slider's whole travel: its range, step and direction. One value because they must agree: a
/// step that does not divide the distance to a shipped default strands the knob on Restore.
struct Scale {
    /// Which end the larger value sits at. `Slider` draws its smallest value leftmost, so a
    /// quantity that reads as more when smaller, such as an interval, is reflected before drawing.
    enum Direction {
        case rising, falling
    }

    let range: ClosedRange<Double>
    let step: Double
    let direction: Direction

    init(_ range: ClosedRange<Double>, by step: Double, running direction: Direction = .rising) {
        self.range = range
        self.step = step
        self.direction = direction
    }

    /// Where `value` sits along the travel. The reflection is its own inverse, so this also reads a
    /// position back into a value; otherwise dragging would move the value a step each time.
    func position(for value: Double) -> Double {
        switch direction {
        case .rising: value
        case .falling: range.lowerBound + range.upperBound - value
        }
    }
}
