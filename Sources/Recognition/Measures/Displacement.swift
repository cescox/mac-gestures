/// How far something has gone from where it started, as a vector in millimetres.
public struct Displacement: Equatable, Sendable {
    /// Across the glass, rightwards positive.
    public let dx: Millimetres
    /// Away from the person, positive.
    public let dy: Millimetres

    public init(dx: Millimetres, dy: Millimetres) {
        self.dx = dx
        self.dy = dy
    }

    /// At least one, or the answer is not a number.
    init(averaging each: [Displacement]) {
        let count = Double(each.count)
        self.init(
            dx: Millimetres(each.reduce(0) { $0 + $1.dx.value } / count),
            dy: Millimetres(each.reduce(0) { $0 + $1.dy.value } / count)
        )
    }

    /// Per axis, so one finger leaping is ignored where a mean would chase it. At least one.
    init(median each: [Displacement]) {
        self.init(
            dx: Millimetres(Self.median(each.map(\.dx.value))),
            dy: Millimetres(Self.median(each.map(\.dy.value)))
        )
    }

    private static func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        let middle = sorted.count / 2
        return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    public var distance: Millimetres {
        Millimetres((dx.value * dx.value + dy.value * dy.value).squareRoot())
    }

    /// The axis it went further along. A tie reads as horizontal and none as right; only a
    /// displacement past the drift is asked, so a person cannot make either.
    var direction: Direction {
        if abs(dx.value) >= abs(dy.value) {
            dx.value >= 0 ? .right : .left
        } else {
            dy.value > 0 ? .up : .down
        }
    }
}
