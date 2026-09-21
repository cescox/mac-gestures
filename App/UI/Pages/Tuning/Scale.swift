import Foundation
import SwiftUI
import struct Recognition.Thresholds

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

    /// Past about sixteen steps the ticks stop reading as stops and become texture.
    var steps: Int { Int(((range.upperBound - range.lowerBound) / step).rounded()) }

    func contains(_ value: Double) -> Bool { range.contains(value) }

    /// In range and on a tick; asked as within a thousandth of a step, as floating point makes
    /// equality approximate.
    func holds(_ value: Double) -> Bool {
        guard contains(value) else { return false }
        let steps = (value - range.lowerBound) / step
        return abs(steps - steps.rounded()) < 0.001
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

extension Scale {
    /// The reflection is applied on the way out and undone on the way back, so no row needs to know
    /// which way its own slider runs.
    func position(of value: Binding<Double>) -> Binding<Double> {
        Binding(
            get: { self.position(for: value.wrappedValue) },
            set: { value.wrappedValue = self.position(for: $0) }
        )
    }
}

extension ThresholdSlider {
    /// What a `Slider` binds to for this one: the value in the units shown, through its own scale.
    /// Here because a `Binding` is SwiftUI's.
    func position(in thresholds: Binding<Thresholds>) -> Binding<Double> {
        scale.position(of: Binding(
            get: { displayed(in: thresholds.wrappedValue) },
            set: { set($0, in: &thresholds.wrappedValue) }
        ))
    }
}
