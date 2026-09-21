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

    public var distance: Millimetres {
        Millimetres((dx.value * dx.value + dy.value * dy.value).squareRoot())
    }

    /// The axis it went further along. A tie reads as horizontal and none as right; only a
    /// displacement past the drift is asked, so a person cannot make either.
    public var direction: Direction {
        if abs(dx.value) >= abs(dy.value) {
            dx.value >= 0 ? .right : .left
        } else {
            dy.value > 0 ? .up : .down
        }
    }
}
