/// Where something is on the glass, in millimetres from the lower left. The stream's normalised
/// pair is converted once, as it is read, so nothing downstream compares unconverted values.
public struct Position: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: Self) -> Millimetres {
        let dx = x - other.x
        let dy = y - other.y
        return Millimetres((dx * dx + dy * dy).squareRoot())
    }
}
