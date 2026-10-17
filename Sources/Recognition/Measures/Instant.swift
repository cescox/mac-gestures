import Foundation

/// A point in time on the event stream's own clock, which agrees with no other clock by any
/// knowable amount. The only sound conversion to a `Date` is measuring from an instant just
/// delivered, so no converter is offered.
///
/// Never `Hashable`: comparing an instant with bare seconds would then compile through
/// `AnyHashable`'s `==` and answer `false`.
public struct Instant: Comparable, Sendable, ExpressibleByFloatLiteral,
    ExpressibleByIntegerLiteral
{
    public let value: TimeInterval

    public init(_ value: TimeInterval) { self.value = value }
    public init(floatLiteral value: Double) { self.init(value) }
    public init(integerLiteral value: Int) { self.init(Double(value)) }

    public static func < (a: Self, b: Self) -> Bool { a.value < b.value }

    /// Negative when `a` is the earlier.
    public static func - (a: Self, b: Self) -> TimeInterval { a.value - b.value }

    public static func + (instant: Self, delay: TimeInterval) -> Self {
        Self(instant.value + delay)
    }

    /// Only tests read it.
    public static func - (instant: Self, delay: TimeInterval) -> Self {
        Self(instant.value - delay)
    }
}
