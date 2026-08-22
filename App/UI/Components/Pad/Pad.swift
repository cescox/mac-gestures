import AppKit
import Frames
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
            /// Whether this dot is one of the tap's own. Lit while a member, which is how the pad
            /// answers can this finger still fire while a palm rests. Membership, never a verdict:
            /// travel is judged only when a cohort resolves, so a finger already past the cap stays
            /// a member, lit, until its refusal.
            var membership: Membership

            /// Three cases because each ending draws differently: a window's close is known in
            /// advance, a lift ends membership with no warning, and a dot never lit must not fade
            /// from a colour it never had.
            enum Membership {
                /// In the group being judged, its window closing in `closesIn`; the light dims
                /// through the last moments. `.infinity` where no window looms.
                case member(closesIn: TimeInterval)
                case ended(since: TimeInterval)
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
        /// Only the proportion is read, so the rectangle draws at its true shape. Nil for no
        /// trackpad in particular: the pad falls back to the shape it reserves.
        var proportions: Size?
    }

    /// How long a tap is worth drawing. The pad's own bound, applied where the moment is read, so
    /// no producer holds a timing constant of the pad's.
    private static let drawsTapFor: TimeInterval = Ripple.staysLitFor + fadeOut

    /// How often the pad redraws. The pad drives itself at it, so two callers cannot sample the
    /// same motion at two rates. Also how long a frame lasts.
    static let redrawsEvery: TimeInterval = 1.0 / 60.0

    static let maxWidth: CGFloat = 380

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

    /// How long a dot takes to fade in. Slow enough that a contact which never resolves is visible,
    /// quick enough that a landing is not a pop. Safe this slow because a lift leaves from the
    /// opacity the arrival reached, so a tap quicker than the ramp fades back out instead of
    /// flashing.
    static let fadeIn: TimeInterval = 0.20

    /// How long a dot takes to fade out once its contact lifts: slower than an arrival, so a
    /// departure lingers. One ramp whoever is drawing, so a live producer and a script cannot make
    /// the same event look like two.
    static let fadeOut: TimeInterval = 0.28

    /// How long the membership light takes to die. Far quicker than `fadeOut`: the flip is
    /// information, and smearing it read as no moment at all.
    private static let membershipFades: TimeInterval = 0.10

    private static let cornerRadius: CGFloat = 12

    /// The glass's tint, top to bottom: flat, it reads as a void. `.primary` so it stays legible in
    /// both appearances.
    private static let glassTopOpacity: CGFloat = 0.11
    private static let glassBottomOpacity: CGFloat = 0.035
    private static let glassEdgeOpacity: CGFloat = 0.18

    /// A function, so the clock is the pad's and the answer is the caller's: how often it is asked
    /// is not the caller's to decide.
    let moment: (Date) -> Moment

    var body: some View {
        TimelineView(.periodic(from: .now, by: Self.redrawsEvery)) { timeline in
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
            // Sized explicitly: a `Canvas` has no size of its own, so `aspectRatio` alone collapsed
            // it to nothing.
            .frame(width: Self.maxWidth, height: Self.maxWidth / Self.ratio(of: moment.proportions))
            .background(Self.glass)
            .clipShape(Self.shape)
        }
        // Centred in a box reserved at the taller known trackpad, so a wider, shorter one changes
        // the rectangle rather than the layout around it.
        .frame(width: Self.drawnSize.width, height: Self.drawnSize.height)
    }

    private static var glass: some View {
        shape
            .fill(LinearGradient(
                colors: [Color.primary.opacity(glassTopOpacity), Color.primary.opacity(glassBottomOpacity)],
                startPoint: .top, endPoint: .bottom))
            .overlay { shape.strokeBorder(Color.primary.opacity(glassEdgeOpacity), lineWidth: 1) }
    }

    private static var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private static func ratio(of proportions: Size?) -> CGFloat {
        guard let size = proportions, size.width > 0, size.height > 0 else {
            return reservedProportions.width / reservedProportions.height
        }
        return size.width / size.height
    }

    // MARK: - Drawing one dot

    /// Geometry within one dot. The fill must reach the border's inner edge, not its centreline, or
    /// an unlit gap makes the dot read as a bullseye.
    private static let fillRadiusFactor: CGFloat = 0.88
    private static let borderWidthFactor: CGFloat = 0.27

    /// Opacities converted from the real thing's pixels rather than guessed: an observed blue level
    /// `b` implies `(b - 33) / 222`.
    private static let restFillOpacity: CGFloat = 0.30
    private static let flareFillGain: CGFloat = 0.36
    private static let borderOpacity: CGFloat = 0.68

    /// The tap a dot is still being drawn acknowledging, nil once past what a tap is drawn for: the
    /// pad's own bound, so a producer reports any age without asking.
    private static func acknowledged(_ age: TimeInterval?) -> TimeInterval? {
        age.flatMap { $0 < drawsTapFor ? $0 : nil }
    }

    /// How lit a dot's colour is: its own membership or any tap it acknowledges, whichever asks for
    /// more. A maximum, so a tap only ever brightens a dot.
    private static func accent(of dot: Moment.Dot, acknowledging ripple: Ripple) -> CGFloat {
        let membership: CGFloat = switch dot.membership {
        case let .member(closesIn): Ripple.smoothstep(CGFloat(closesIn / membershipFades))
        case let .ended(since): 1 - Ripple.smoothstep(CGFloat(since / membershipFades))
        case .out: 0
        }
        return max(membership, ripple.accent)
    }

    /// How visible a dot is. A tap holds a dot up and never takes one away: the brighter of the two
    /// keeps an acknowledgement lit after the fingers that made it have gone.
    private static func opacity(of dot: Moment.Dot) -> CGFloat {
        let present: CGFloat = switch dot.presence {
        case let .landed(since): Ripple.smoothstep(CGFloat(since / fadeIn))
        // The arrival factor first: a contact quicker than the ramp dims back out rather than
        // brightening on the way off the glass.
        case let .lifted(since, after):
            Ripple.smoothstep(CGFloat(after / fadeIn)) * (1 - Ripple.smoothstep(CGFloat(since / fadeOut)))
        }
        guard let age = acknowledged(dot.tapAge) else { return present }
        return max(tapOpacity(age: age), present)
    }

    /// How visible a tap's own marks are: full while it stays lit, then out on the fade-out,
    /// dimming the dot and the ring it shed together.
    private static func tapOpacity(age: TimeInterval) -> CGFloat {
        guard age > Ripple.staysLitFor else { return 1 }
        return 1 - Ripple.smoothstep(CGFloat((age - Ripple.staysLitFor) / fadeOut))
    }

    private static func drawDot(_ ripple: Ripple, accent: CGFloat, opacity: CGFloat, at position: Point, in size: CGSize, into context: inout GraphicsContext) {
        guard opacity > 0.001 else { return }
        let center = point(position, in: size)
        let color = Self.color(accent: accent)
        let dotRadius = radius * ripple.scale

        context.fill(
            Path(ellipseIn: circle(at: center, radius: dotRadius * fillRadiusFactor)),
            with: .color(color.opacity((restFillOpacity + flareFillGain * ripple.flare) * opacity))
        )
        context.stroke(
            Path(ellipseIn: circle(at: center, radius: dotRadius)),
            with: .color(color.opacity(borderOpacity * opacity)),
            lineWidth: radius * borderWidthFactor
        )
    }

    /// A dot's colour, from grey at 0 to the full accent at 1. The user's own accent, resolved per
    /// draw, so a changed accent or appearance needs no relaunch.
    private static func color(accent: CGFloat) -> Color {
        let quiet = NSColor.systemGray
        let raw = NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue
        let lit = raw.blended(withFraction: 0.14, of: .white) ?? raw
        let blend = min(1, max(0, accent))
        return Color(nsColor: quiet.blended(withFraction: blend, of: lit) ?? lit)
    }

    // MARK: - The ring a tap sheds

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
            let shedRadius = radius * Ripple.lerp(1, ShedRing.reach, eased)
            // Its own fade only: a ring dies with the ripple, long before the tap that shed it
            // begins to fade.
            let shedOpacity = borderOpacity * pow(1 - progress, ShedRing.fadePower)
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
                    lineWidth: radius * borderWidthFactor * ShedRing.width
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
