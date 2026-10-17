import Foundation

extension Scale {
    var steps: Int { Int(((range.upperBound - range.lowerBound) / step).rounded()) }

    func contains(_ value: Double) -> Bool { range.contains(value) }

    /// Floating point makes the second half approximate, so it is asked as near enough to a whole
    /// number of steps.
    func holds(_ value: Double) -> Bool {
        guard contains(value) else { return false }
        let steps = (value - range.lowerBound) / step
        return abs(steps - steps.rounded()) < 0.001
    }
}
