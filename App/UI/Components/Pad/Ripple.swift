import Foundation

/// Everything a tap of a given age moves like: the squash, the fill's flare, the colour it takes
/// and the ring it sheds. One `duration` scales the whole motion, so the phase boundaries are
/// fractions of it and a faster ripple keeps its shape.
struct Ripple {
    /// One whole squash, rebound and shed.
    private static let duration: TimeInterval = 0.24
    /// How long a tap holds at full brightness after the rebound, so it is seen to have fired.
    private static let dwell: TimeInterval = 0.35
    /// How long a tap stays at full brightness: the ripple, then the dwell. The fade after is the
    /// pad's.
    static let staysLitFor: TimeInterval = duration + dwell

    /// The dot is at its smallest here. The size change is over early, so taps can overlap.
    private static let squashEnd: CGFloat = 0.12
    private static let reboundEnd: CGFloat = 0.33
    private static let minScale: CGFloat = 0.74

    /// The dot's own size, 1 at rest. A tap squashes fill and border together.
    let scale: CGFloat
    /// 0…1 of extra fill brightness, peaking when the dot is smallest: the fill turning hot as it
    /// compresses is what stops the squash reading as the dot merely receding.
    let flare: CGFloat
    /// 0 grey, 1 fully lit toward the accent: the tap's own share, of which the pad takes the
    /// greater with the dot's own membership.
    let accent: CGFloat
    /// How far the shed ring has flown: 0 at the dot's resting edge, 1 at its reach; nil at rest.
    /// It leaves at the moment of impact, never off the rebound: a delayed ring would space the
    /// onsets of fast double taps evenly, and they would stop reading as two taps.
    let shed: CGFloat?

    static let rest = Ripple(scale: 1, flare: 0, accent: 0, shed: nil)

    /// A tap `age` seconds after it fired. Any age is safe: past the ripple the dot is home at full
    /// size and stays lit. Whether a tap that old is still drawn is the pad's call.
    static func at(_ age: TimeInterval) -> Ripple {
        guard age > 0 else { return .rest }
        let p = CGFloat(age / duration)

        var scale: CGFloat = 1
        if p < squashEnd {
            scale = lerp(1, minScale, smoothstep(p / squashEnd))
        } else if p < reboundEnd {
            let q = (p - squashEnd) / (reboundEnd - squashEnd)
            scale = lerp(minScale, 1, 1 - (1 - q) * (1 - q))
        }

        // Derived from the squash, not timed separately, so the two cannot drift apart.
        let flare = min(1, max(0, (1 - scale) / (1 - minScale)))
        return Ripple(scale: scale, flare: flare, accent: accent(p), shed: p < 1 ? p : nil)
    }

    /// Rises over the squash, and stays lit for the rest of the tap.
    private static func accent(_ p: CGFloat) -> CGFloat {
        smoothstep(p / squashEnd)
    }
}

/// Smoothstep and linear interpolation, nested on the type whose shape they describe.
extension Ripple {
    static func smoothstep(_ t: CGFloat) -> CGFloat {
        let c = min(1, max(0, t))
        return c * c * (3 - 2 * c)
    }

    static func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
}
