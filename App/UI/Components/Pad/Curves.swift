import CoreGraphics

/// The two curves the pad is drawn with, read by `Pad` and `Ripple` alone.
enum Curves {
    /// Eased at both ends, clamped to 0…1: a fraction past the end, or a negative countdown, reads
    /// directly.
    static func smoothstep(_ t: CGFloat) -> CGFloat {
        let c = min(1, max(0, t))
        return c * c * (3 - 2 * c)
    }

    /// Unclamped, so a caller may run past either end deliberately.
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
}
