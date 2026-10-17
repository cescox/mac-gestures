/// A position as the stream reports it, normalised per axis from the lower left. Not metric:
/// nothing is decided from one until a `Size` has converted it.
public struct Point: Equatable, Sendable {
    public let x: Double
    public let y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}
