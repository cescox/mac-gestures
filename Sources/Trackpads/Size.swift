import Recognition

/// A trackpad's physical dimensions in millimetres: the only way to turn a `Point` into a
/// `Position`.
public struct Size: Equatable, Sendable {
    public let width: Double
    public let height: Double

    /// `NSTouch.deviceSize` arrives in points at 72 dpi.
    public init(pointsWide width: Double, pointsHigh height: Double) {
        self.width = width * 25.4 / 72
        self.height = height * 25.4 / 72
    }

    public init(millimetresWide width: Double, high height: Double) {
        self.width = width
        self.height = height
    }

    public func position(of point: Point) -> Position {
        Position(x: point.x * width, y: point.y * height)
    }

    /// For drawing the glass. A trackpad with no dimensions answers the lower left.
    public func point(of position: Position) -> Point {
        guard width > 0, height > 0 else { return Point(x: 0, y: 0) }
        return Point(x: position.x / width, y: position.y / height)
    }
}
