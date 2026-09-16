import AppKit
import Recognition
import SwiftUI

/// The trackpad's glass, and what is on it: a dot for each contact, and the rings taps have shed.
/// Every duration and curve lives here, so a live pad and a demonstration cannot draw the same
/// event two ways. Nothing is drawn per frame: every change is handed to Core Animation. No dot is
/// drawn by what a contact is: thumb, palm or resting finger.
struct Pad: View {
    /// One dot on the glass. A tap marks a dot, never brings one of its own.
    struct Dot: Identifiable {
        /// What the caller calls this dot. Never a position: a finger that lifts and lands again
        /// must read as a new dot, and one that moves must not.
        let id: AnyHashable
        let at: Point
        /// Whether it can still be part of a tap. Lit while it is, which is how the pad answers can
        /// this finger still fire while a palm rests. Membership, never a verdict: travel is judged
        /// only once a group settles, so a finger already past the cap stays a member, lit, until
        /// its refusal.
        var lit = true
        /// The tap this dot is acknowledging. It squashes once whenever this becomes a different
        /// tap, including on its first appearance, which is how a settled tap's marks take over
        /// from the fingers. Named by the caller, like `id`. Singular: taps overlap, and a dot
        /// cannot be squashed twice.
        var acknowledging: AnyHashable?
    }

    /// One ring, at a position a tap fired from, frozen there. Its own thing rather than part of a
    /// dot, because it outlives the dot that shed it: an older tap goes on ringing while a newer
    /// one speaks for the dots.
    struct Ring: Identifiable {
        /// What the caller calls this ring. Two rings of one tap are two, and never another tap's.
        let id: AnyHashable
        let at: Point
    }

    let dots: [Dot]
    /// A list: taps overlap as the ordinary case, since a double tap's second fires while the
    /// first's ring is still flying, and none replaces or truncates another.
    let rings: [Ring]
    /// The engine's palm guard, or nil while it is off.
    let palmGuard: PalmGuard?

    // MARK: - What a caller has to know about the pad's own clock

    /// How long a tap's own dots stay lit before they leave. Published because a caller has to stop
    /// handing them over at some point; the fade below then carries them out.
    static let acknowledgesTapFor: TimeInterval = Ripple.staysLitFor

    /// How long a tap is worth drawing altogether: it stays lit, then leaves on the lifted-contact
    /// fade.
    static let drawsTapFor: TimeInterval = acknowledgesTapFor + fadeOut

    /// When a dot whose group's window closes at `closes` starts going grey. The light dies through
    /// the close, not at it: half the fade runs either side, so ending there would warn while a tap
    /// was still good and starting there would not warn at all. A caller draws from whether this
    /// has passed and schedules its next look for the instant it does.
    static func dimStarts(before closes: Date) -> Date {
        closes.addingTimeInterval(-membershipFades / 2)
    }

    // MARK: - Sizes

    private static let maxWidth: CGFloat = 380

    /// A point value, not a fraction of `maxWidth`: tied to it, the dot would rescale on a ratio
    /// nothing had re-measured.
    fileprivate static let radius: CGFloat = 19

    /// How far apart neighbouring fingertips are drawn. Wide enough that neighbouring pairs read as
    /// two marks with their halos lit; re-check it if `radius` moves.
    private static let fingertipDistance: CGFloat = 56

    /// How far the thumb hangs below the middle pair of fingertips. The pad's own, not the sidebar
    /// icon's: this pad's dots and halos fill a different share of `fingertipDistance`.
    private static let thumbDrop: CGFloat = 118

    /// Where a hand's fingertips sit on this pad, in points from its centre.
    static func hand(fingers: Int) -> [CGVector] {
        HandDiagram.fingertips(of: fingers, spacing: fingertipDistance, thumbDrop: thumbDrop)
    }

    static let drawnSize = CGSize(
        width: maxWidth,
        height: maxWidth / (reservedProportions.width / reservedProportions.height))

    /// A Magic Trackpad's proportions. Several trackpads can be attached at once, so the pad
    /// pictures none in particular: following whichever spoke last would resize it as attention
    /// moved between them. Not `private`: `GuardedArea` draws at the same scale.
    static let reservedProportions = Size(millimetresWide: 156, high: 110)

    // MARK: - Durations, and the curves they are run on

    /// How long a dot takes to fade in. It must finish inside the shortest tap window the slider
    /// allows, or a dot would still be arriving as its light begins to die; much quicker and a
    /// landing reads as a pop.
    static let fadeIn: TimeInterval = 0.10

    /// How long a dot takes to fade out once its contact lifts, and how a tap ends: slower than an
    /// arrival, so a departure lingers. A dot leaves the same way whatever put it there.
    static let fadeOut: TimeInterval = 0.28

    /// How long the membership light takes to die. Far quicker than `fadeOut`: the flip is
    /// information, and smearing it reads as no moment at all.
    static let membershipFades: TimeInterval = 0.20

    /// Anything appearing on or leaving the glass. One transition, so a lift mid-arrival reverses
    /// from the opacity reached and a dot never brightens by leaving.
    fileprivate static let fading: AnyTransition = .asymmetric(
        insertion: .opacity.animation(.easeInOut(duration: fadeIn)),
        removal: .opacity.animation(.easeInOut(duration: fadeOut)))

    /// A dot arriving or leaving: `fading`, except that a dot arriving already acknowledging a tap
    /// arrives lit, taking over from the fingers that made it.
    fileprivate static func presence(acknowledging: Bool) -> AnyTransition {
        guard acknowledging else { return fading }
        return .asymmetric(
            insertion: .identity,
            removal: .opacity.animation(.easeInOut(duration: fadeOut)))
    }

    /// The membership light dying, centred on the window's close.
    fileprivate static let dimming = Animation.easeInOut(duration: membershipFades)

    // MARK: - How one dot is drawn
    /// Fill and border sizes and opacities. The fill must reach the border's inner edge, not its
    /// centreline, or the dot reads as a bullseye.
    fileprivate enum Ink {
        static let fillRadiusFactor: CGFloat = 0.88
        static let borderWidthFactor: CGFloat = 0.27

        static let restFillOpacity: CGFloat = 0.30
        static let flareFillGain: CGFloat = 0.36
        static let borderOpacity: CGFloat = 0.68
    }

    /// Deliberately bolder than macOS's own ring, which is too faint for its outer travel to be
    /// told apart from a neighbouring dot.
    fileprivate enum Flight {
        static let width: CGFloat = 1.1
        /// How far it gets before it dies, in multiples of the dot's rest radius.
        static let reach: CGFloat = 1.95
        /// Blur as a fraction of the dot's radius, applied over the ring's travel so a widening
        /// ring does not soften as it goes.
        static let softness: CGFloat = 0.10
    }

    /// The one grey on the pad, shared by an unlit dot and `GuardedArea`'s hatching.
    static let grey = Color(nsColor: .systemGray)

    /// An unlit dot's opacity, so a contact that can no longer tap does not hold the eye. On the
    /// alpha, so it works over any background.
    private static let greyDrawsAt: CGFloat = 0.5

    /// A dot's colour: the user's accent when lit, grey when not. Resolved as the view draws, so
    /// a changed accent applies without a relaunch.
    fileprivate static func colour(lit: Bool) -> Color {
        guard lit else { return grey.opacity(greyDrawsAt) }
        let raw = NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue
        return Color(nsColor: raw.blended(withFraction: 0.14, of: .white) ?? raw)
    }

    /// From the engine's normalised, lower-left geometry to the glass's top-left points.
    fileprivate static func place(_ at: Point) -> CGPoint {
        CGPoint(x: at.x * drawnSize.width, y: (1 - at.y) * drawnSize.height)
    }

    var body: some View {
        ZStack {
            // Present only with a guard, so it fades in and out but a change of width redraws.
            if let palmGuard {
                GuardedArea(of: palmGuard).transition(Self.fading)
            }
            ForEach(dots) { DrawnDot(dot: $0) }
            // Over the dots: a ring travels out across whatever is beside it.
            ForEach(rings) { DrawnRing(at: $0.at) }
        }
        .frame(width: Self.drawnSize.width, height: Self.drawnSize.height)
        .background(EmptyPad())
        .clipShape(EmptyPad.shape(across: Self.maxWidth))
    }
}

/// One dot, drawn: a crisp fill inside a border that rides its edge, squashing together.
private struct DrawnDot: View {
    let dot: Pad.Dot

    /// True from a tap's strike until the rebound is over; one flag keeps size and flare in step.
    @State private var squashed = false

    private static let fill = Pad.radius * 2 * Pad.Ink.fillRadiusFactor

    var body: some View {
        let colour = Pad.colour(lit: dot.lit)
        return ZStack {
            // Crisp, as the real one is. Only the shed ring is soft.
            Circle()
                .fill(colour)
                .opacity(Pad.Ink.restFillOpacity + Pad.Ink.flareFillGain * (squashed ? 1 : 0))
                .frame(width: Self.fill, height: Self.fill)
            Circle()
                .stroke(colour, lineWidth: Pad.radius * Pad.Ink.borderWidthFactor)
                .opacity(Pad.Ink.borderOpacity)
                .frame(width: Pad.radius * 2, height: Pad.radius * 2)
        }
        .scaleEffect(squashed ? Ripple.minScale : 1)
        .animation(Pad.dimming, value: dot.lit)
        .position(Pad.place(dot.at))
        .transition(Pad.presence(acknowledging: dot.acknowledging != nil))
        // Also on arrival: a settled tap's own marks are born acknowledging.
        .task(id: dot.acknowledging) {
            guard dot.acknowledging != nil else { return }
            withAnimation(Ripple.squashing) {
                squashed = true
            } completion: {
                withAnimation(Ripple.rebounding) { squashed = false }
            }
        }
    }
}

/// One ring, drawn: it leaves the dot's resting edge as soon as it exists.

/// Out from the *resting* edge, not the squashed one: starting inside the border would pop the ring
/// in, and the eye counts a pop as a further tap.
private struct DrawnRing: View {
    let at: Point

    @State private var flown = false

    var body: some View {
        Circle()
            .stroke(
                Pad.colour(lit: true),
                lineWidth: Pad.radius * Pad.Ink.borderWidthFactor * Pad.Flight.width)
            .frame(width: Pad.radius * 2, height: Pad.radius * 2)
            .scaleEffect(flown ? Pad.Flight.reach : 1)
            .animation(Ripple.flying, value: flown)
            .opacity(flown ? 0 : Pad.Ink.borderOpacity)
            .animation(Ripple.dying, value: flown)
            .blur(radius: Pad.radius * Pad.Flight.softness)
            .position(Pad.place(at))
            .onAppear { flown = true }
    }
}
