
/// A distance on the glass. Its own type so a duration beside it in `Thresholds` cannot fill it.
public struct Millimetres: Comparable, Sendable, ExpressibleByFloatLiteral,
    ExpressibleByIntegerLiteral
{
    public let value: Double

    public init(_ value: Double) { self.value = value }
    public init(floatLiteral value: Double) { self.init(value) }
    public init(integerLiteral value: Int) { self.init(Double(value)) }

    public static func < (a: Self, b: Self) -> Bool { a.value < b.value }
}
