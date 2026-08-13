/// A point on a trackpad: (0,0) is the lower left, (1,1) the upper right. Normalised per
/// axis, so not a metric space: a distance needs a `Size` to convert through.
public struct Point: Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// A real distance on the glass. The unit is in the type because positions are normalised per
/// axis, so the same journey is a different number in normalised coordinates, and nothing may
/// compare the two.
public struct Millimetres: Comparable, Sendable, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral {
    public let value: Double

    public init(_ value: Double) {
        self.value = value
    }

    public init(floatLiteral value: Double) {
        self.init(value)
    }

    public init(integerLiteral value: Int) {
        self.init(Double(value))
    }

    public static func < (a: Self, b: Self) -> Bool { a.value < b.value }
}

/// A trackpad's physical dimensions in millimetres, the only way to turn a normalised position
/// into a real distance. Plain numbers rather than `Millimetres`: a distance is what it produces.
public struct Size: Sendable {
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

    /// Positions are normalised per axis, so a distance only exists once converted through a size.
    public func millimetres(from a: Point, to b: Point) -> Millimetres {
        let dx = (a.x - b.x) * width
        let dy = (a.y - b.y) * height
        return Millimetres((dx * dx + dy * dy).squareRoot())
    }
}
