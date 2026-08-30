import AppKit
import Recognition
import Trackpads
import SwiftUI

/// The trackpad's glass, drawn from whatever moment the caller hands it: dots, and the rings taps
/// have shed. Every duration and curve lives here, so a live producer and a demonstration cannot
/// draw the same event two ways. No dot is drawn by what a contact is: thumb, palm or resting
/// finger.
struct Pad: View {
    struct Moment {
        /// One dot on the glass. A tap marks a dot, never brings one of its own. Ages and
        /// countdowns throughout, never dates, so a producer and the pad never have to agree on a
        /// clock.
        struct Dot {
            var position: Point
            var presence: Presence
            /// How long ago the tap this dot is acknowledging fired. Singular: a dot has one size
            /// at any instant, so the producer names the one that speaks for it.
            var tapAge: TimeInterval?
            /// Whether this dot can still be part of a tap. Lit while a member, which is how the
            /// pad answers can this finger still fire while a palm rests. Membership, never a
            /// verdict: travel is judged only once a group settles, so a finger already past the
            /// cap stays a member, lit, until its refusal.
            var membership: Membership

            /// Three cases because each ending draws differently: a window's close is known in
            /// advance, a lift ends membership with no warning, and a dot never lit must not fade
            /// from a colour it never had.
            enum Membership {
                /// In the group still in play, its time running out in `closesIn`. `.infinity`
                /// where nothing looms.
                case member(closesIn: TimeInterval)
                /// A lift ended it `since` ago; `closingFrom` is what was left on its countdown
                /// when the finger went. Both terms: a dot lifted near the end of its window is
                /// already part-way to grey, and a fade restarted at full colour would brighten it.
                case ended(closingFrom: TimeInterval, since: TimeInterval)
                /// Nothing left to draw: never in the group, or the window closed and `member` drew
                /// the light dying.
                case out
            }

            enum Presence {
                case landed(since: TimeInterval)
                /// Gone and fading where its dot was last drawn. A lift before the fade-in
                /// completes leaves from the opacity the arrival reached: a dot never brightens by
                /// leaving.
                case lifted(since: TimeInterval, after: TimeInterval)
            }
        }

        /// One tap, at the positions it fired from, frozen there since an acknowledgement follows
        /// nothing. Positions shed rings, never dots. A ring outlives the dot that shed it, so an
        /// older tap can go on ringing while a newer one speaks for the dots.
        struct Tap {
            var positions: [Point]
            /// How long ago it fired. Unbounded: how long a tap is worth drawing is the pad's own
            /// bound, so a producer reports every tap it still remembers.
            var age: TimeInterval
        }

        var dots: [Dot]
        /// A list: taps overlap as the ordinary case, since a double tap's second fires while the
        /// first's ring is still flying, and none replaces or truncates another.
        var taps: [Tap]
        /// A specific trackpad's physical dimensions, of which the pad reads only the proportion.
        /// Nil where no one device is pictured: following whichever trackpad spoke last would
        /// resize the rectangle as attention moved between them.
        var proportions: Size?
    }

    /// What to draw, at whatever instant the pad asks about. A function, so the clock is the pad's
    /// and the answer the caller's.
    let moment: (Date) -> Moment

    /// How long a tap is worth drawing. The pad's own bound, applied where the moment is read, so
    /// no producer holds a timing constant of the pad's.
    static let drawsTapFor: TimeInterval = Ripple.staysLitFor + fadeOut

    private static let maxWidth: CGFloat = 380

    /// A point value, not a fraction of `maxWidth`: tied to it, the dot would rescale on a ratio
    /// nothing had re-measured.
    private static let radius: CGFloat = 19

    /// How wide a hand is drawn across this pad. Published because only the pad knows what its dots
    /// need: wide enough that neighbouring pairs read as two marks. Re-check it if `radius` moves.
    static let handWidth: CGFloat = 180

    static let drawnSize = CGSize(
        width: maxWidth,
        height: maxWidth / (reservedProportions.width / reservedProportions.height))

    /// A Magic Trackpad's proportions, tall enough that a wider, shorter trackpad's rectangle sits
    /// inside the same box: a different trackpad changes the rectangle, never the layout around it.
    private static let reservedProportions = Size(millimetresWide: 156, high: 110)

    /// How long a dot takes to fade in. It must finish inside the tap window, or a dot would still
    /// be arriving as its light begins to die; much quicker and a landing reads as a pop. A lift
    /// leaves from the opacity the arrival reached, so a tap quicker than the ramp fades back out.
    static let fadeIn: TimeInterval = 0.10

    /// How long a dot takes to fade out once its contact lifts, and how a tap ends: slower than an
    /// arrival, so a departure lingers. A dot leaves the same way whatever put it there.
    static let fadeOut: TimeInterval = 0.28

    /// How long the membership light takes to die. Far quicker than `fadeOut`: the flip is
    /// information. Centred on the close, not finished by it: ending there would warn while a tap
    /// was still good, and starting there would give no warning.
    static let membershipFades: TimeInterval = 0.20

    /// Geometry within one dot. The fill must reach the border's inner edge, not its centreline, or
    /// an unlit gap makes the dot read as a bullseye.
    private enum DrawnDot {
        static let fillRadiusFactor: CGFloat = 0.88
        static let borderWidthFactor: CGFloat = 0.27

        static let restFillOpacity: CGFloat = 0.30
        static let flareFillGain: CGFloat = 0.36
        static let borderOpacity: CGFloat = 0.68
    }

    /// Deliberately bolder than macOS's own ring, which is too faint for its outer travel to be
    /// told apart from a neighbouring dot.
    private enum ShedRing {
        static let width: CGFloat = 1.1
        /// How far it gets before it dies, in multiples of the dot's rest radius.
        static let reach: CGFloat = 1.95
        /// Blur, as a fraction of the dot's radius: the one soft thing on the pad.
        static let softness: CGFloat = 0.10
        static let fadePower: CGFloat = 1.1
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let moment = moment(timeline.date)
            Canvas { context, size in
                for dot in moment.dots {
                    let ripple = Self.acknowledged(dot.tapAge).map(Ripple.at) ?? .rest
                    Self.drawDot(
                        ripple, accent: Self.accent(of: dot, acknowledging: ripple),
                        opacity: Self.opacity(of: dot), at: dot.position, in: size, into: &context)
                }
                Self.drawRings(moment.taps, in: size, into: &context)
            }
            // Sized explicitly: a `Canvas` has no size of its own, so `aspectRatio` alone collapses
            // it to nothing.
            .frame(width: Self.maxWidth, height: Self.maxWidth / Self.ratio(of: moment.proportions))
            .background(EmptyPad())
            .clipShape(EmptyPad.shape(across: Self.maxWidth))
        }
        .frame(width: Self.drawnSize.width, height: Self.drawnSize.height)
    }

    private static func ratio(of proportions: Size?) -> CGFloat {
        guard let size = proportions, size.width > 0, size.height > 0 else {
            return reservedProportions.width / reservedProportions.height
        }
        return size.width / size.height
    }

    // MARK: - Drawing one dot

    /// The tap a dot is still being drawn acknowledging, nil once past what a tap is drawn for:
    /// past the bound the dot is exactly as with no tap, fade included.
    private static func acknowledged(_ age: TimeInterval?) -> TimeInterval? {
        age.flatMap { $0 < drawsTapFor ? $0 : nil }
    }

    /// How lit a dot's colour is: its own membership or any tap it acknowledges, whichever asks for
    /// more. A maximum, so a tap only ever brightens a dot.
    private static func accent(of dot: Moment.Dot, acknowledging ripple: Ripple) -> CGFloat {
        let membership: CGFloat = switch dot.membership {
        case let .member(closesIn): dimming(closesIn)
        case let .ended(closingFrom, since):
            dimming(closingFrom) * (1 - Curves.smoothstep(CGFloat(since / membershipFades)))
        case .out: 0
        }
        return max(membership, ripple.accent)
    }

    /// The light as its window runs out, centred on the close: full half a fade before it, half-lit
    /// at it, grey half a fade after.
    static func dimming(_ closesIn: TimeInterval) -> CGFloat {
        Curves.smoothstep(CGFloat((closesIn + membershipFades / 2) / membershipFades))
    }

    /// How visible a dot is. A tap holds a dot up and never takes one away: the brighter of the two
    /// keeps an acknowledgement lit after the fingers that made it have gone.
    private static func opacity(of dot: Moment.Dot) -> CGFloat {
        let present: CGFloat = switch dot.presence {
        case let .landed(since): Curves.smoothstep(CGFloat(since / fadeIn))
        case let .lifted(since, after):
            Curves.smoothstep(CGFloat(after / fadeIn)) * (1 - Curves.smoothstep(CGFloat(since / fadeOut)))
        }
        guard let age = acknowledged(dot.tapAge) else { return present }
        return max(tapOpacity(age: age), present)
    }

    /// How visible a tap's own marks are: full while it stays lit, then out on the fade-out,
    /// dimming the dot and the ring it shed together.
    private static func tapOpacity(age: TimeInterval) -> CGFloat {
        guard age > Ripple.staysLitFor else { return 1 }
        return 1 - Curves.smoothstep(CGFloat((age - Ripple.staysLitFor) / fadeOut))
    }

    private static func drawDot(_ ripple: Ripple, accent: CGFloat, opacity: CGFloat, at position: Point, in size: CGSize, into context: inout GraphicsContext) {
        guard opacity > 0.001 else { return }
        let center = point(position, in: size)
        let color = Self.color(accent: accent)
        let dotRadius = radius * ripple.scale

        context.fill(
            Path(ellipseIn: circle(at: center, radius: dotRadius * DrawnDot.fillRadiusFactor)),
            with: .color(color.opacity((DrawnDot.restFillOpacity + DrawnDot.flareFillGain * ripple.flare) * opacity))
        )
        context.stroke(
            Path(ellipseIn: circle(at: center, radius: dotRadius)),
            with: .color(color.opacity(DrawnDot.borderOpacity * opacity)),
            lineWidth: radius * DrawnDot.borderWidthFactor
        )
    }

    /// A dot's colour, from grey at 0 to the full accent at 1: the user's own accent, resolved per
    /// draw. How solid the unlit end is. A dot with no light is a contact the engine has nothing to
    /// say about, so it should not hold the eye; carried on the alpha, so it works over any
    /// background.
    private static let greyDrawsAt: CGFloat = 0.5

    private static func color(accent: CGFloat) -> Color {
        let quiet = NSColor.systemGray
        let raw = NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue
        let lit = raw.blended(withFraction: 0.14, of: .white) ?? raw
        let blend = min(1, max(0, accent))
        // Rides the same blend as the hue, so the dot solidifies as it lights rather than stepping
        // up once it has.
        return Color(nsColor: quiet.blended(withFraction: blend, of: lit) ?? lit)
            .opacity(Curves.lerp(greyDrawsAt, 1, blend))
    }

    // MARK: - The ring a tap sheds

    /// Expands each tap into one ring per position. One blurred layer covers every ring, so
    /// overlapping rings are not double-blurred where they cross.
    private static func drawRings(_ taps: [Moment.Tap], in size: CGSize, into context: inout GraphicsContext) {
        let shedding = taps.flatMap { tap -> [(center: CGPoint, radius: CGFloat, opacity: CGFloat, color: Color)] in
            let ripple = Ripple.at(tap.age)
            // A ring's whole flight is the ripple: a tap that has finished shedding contributes
            // nothing.
            guard let progress = ripple.shed else { return [] }
            let eased = 1 - (1 - progress) * (1 - progress)
            // Out from the dot's resting edge, not its squashed one: starting there would pop the
            // ring into existence inside the border, and a pop reads as a further tap.
            let shedRadius = radius * Curves.lerp(1, ShedRing.reach, eased)
            // Its own fade only: a ring dies with the ripple, long before the tap that shed it
            // begins to fade.
            let shedOpacity = DrawnDot.borderOpacity * pow(1 - progress, ShedRing.fadePower)
            guard shedOpacity > 0.001 else { return [] }
            let color = color(accent: ripple.accent)
            return tap.positions.map { (point($0, in: size), shedRadius, shedOpacity, color) }
        }
        guard !shedding.isEmpty else { return }

        context.drawLayer { layer in
            layer.addFilter(.blur(radius: radius * ShedRing.softness))
            for ring in shedding {
                layer.stroke(
                    Path(ellipseIn: circle(at: ring.center, radius: ring.radius)),
                    with: .color(ring.color.opacity(ring.opacity)),
                    lineWidth: radius * DrawnDot.borderWidthFactor * ShedRing.width
                )
            }
        }
    }

    // MARK: - Geometry

    /// From the engine's normalised, lower-left geometry to the canvas's top-left points.
    private static func point(_ normalised: Point, in size: CGSize) -> CGPoint {
        CGPoint(x: normalised.x * size.width, y: (1 - normalised.y) * size.height)
    }

    private static func circle(at center: CGPoint, radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }
}
