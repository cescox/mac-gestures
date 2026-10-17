/// Where something is on the glass, in millimetres from the lower left. The engine converts a
/// `Point` once, as it reads a touch, so nothing downstream can forget to.
public struct Position: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: Self) -> Millimetres {
        (self - other).distance
    }

    public static func - (end: Self, start: Self) -> Displacement {
        Displacement(dx: Millimetres(end.x - start.x), dy: Millimetres(end.y - start.y))
    }

    public static func + (start: Self, way: Displacement) -> Self {
        Self(x: start.x + way.dx.value, y: start.y + way.dy.value)
    }
}
