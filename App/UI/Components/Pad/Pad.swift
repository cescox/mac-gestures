import AppKit
import Recognition
import SwiftUI

/// The trackpad's glass, and a dot for each contact on it. The caller says what is there; how it
/// looks and moves is the pad's alone. Nothing is drawn per frame except a sliding dot's tail, so a
/// pad nobody sees costs nothing. No dot is drawn by what a contact is: thumb, palm or resting.
struct Pad: View {
    let dots: [Dot]
    /// The engine's palm guard, or nil while it is off.
    let palmGuard: PalmGuard?
    let glass: Glass

    init(dots: [Dot], palmGuard: PalmGuard?, glass: Glass = .full) {
        self.dots = dots
        self.palmGuard = palmGuard
        self.glass = glass
    }

    // MARK: - What a caller has to know about the pad's own clock

    /// How long a tap's own dots stay lit; a caller stops handing them over after this.
    static let acknowledgement: TimeInterval = Ripple.acknowledgement

    /// When a dot lit until `closes` starts going grey: half the fade runs before the window shuts,
    /// so the dot is midway to grey just as taps stop being accepted.
    static func dimStarts(before closes: Date) -> Date {
        closes.addingTimeInterval(-dim / 2)
    }

    // MARK: - Sizes

    /// The glass a pad draws on: its width, and where a normalised point lands on it. A dot is
    /// the same size on every glass, as in macOS's own demonstration pane. Passed through the
    /// environment, so a `Dot` stays a plain value a script can build off the main actor.
    struct Glass: Equatable {
        /// The width Tuning's live pad draws at. A pad handed no glass draws on this one.
        static let full = Glass(width: 380)

        let width: CGFloat

        var size: CGSize {
            CGSize(
                width: width,
                height: width / (Pad.reservedProportions.width / Pad.reservedProportions.height))
        }

        /// From the engine's normalised, lower-left geometry to the glass's top-left points.
        func place(_ at: Point) -> CGPoint {
            CGPoint(x: at.x * size.width, y: (1 - at.y) * size.height)
        }

        /// The stage for a script of this many fingers: the hand placed where this glass puts it.
        /// `spacing` and `thumbDrop` are in points; `reach` is a share of this glass's width.
        func stage(fingers: Int, spacing: CGFloat, thumbDrop: CGFloat, reach: CGFloat) -> Stage {
            let hand = HandDiagram.fingertips(of: fingers, spacing: spacing, thumbDrop: thumbDrop)
            return Stage(
                hand: hand.map { Point(x: 0.5 + $0.dx / size.width, y: 0.5 + $0.dy / size.height) },
                reach: Stage.Reach(across: reach, up: reach * size.width / size.height),
                arrival: arrival, departure: departure, press: press, travel: Travel.duration)
        }
    }

    /// In points, not a fraction of the glass, so a dot is the same size on every glass.
    static let radius: CGFloat = 19

    /// What a script needs of this pad to write a performance on it. A plain value, so a test can
    /// build one from a few points and figures of its own.
    struct Stage {
        let hand: [Point]
        /// How far a travel carries a dot along each axis; a `Point` is a share of an axis.
        let reach: Reach
        let arrival: TimeInterval
        let departure: TimeInterval
        let press: TimeInterval
        let travel: TimeInterval

        struct Reach {
            let across: Double
            let up: Double
        }
    }

    /// A Magic Trackpad's proportions. Several trackpads can be attached at once, so the pad
    /// pictures none in particular: following whichever spoke last would resize it as attention
    /// moved between them. Not `private`: `GuardedArea` draws at the same scale.
    static let reservedProportions = Size(millimetresWide: 156, high: 110)

    // MARK: - Durations, and the curves they are run on

    /// How long a dot takes to fade in. It has to finish inside the tap window, a slider this is
    /// not, so it sits at the quick end of what still reads as an arrival; much quicker and a
    /// landing reads as a pop.
    static let arrival: TimeInterval = 0.10

    /// How long a dot takes to fade out once its contact lifts, and how a tap ends: slower than an
    /// arrival, so a departure lingers. A dot leaves the same way whatever put it there.
    static let departure: TimeInterval = 0.28

    /// How long the membership light takes to die. Far quicker than `departure`: the flip is
    /// information, and smearing it reads as no moment at all.
    static let dim: TimeInterval = 0.20
    static let dimming = Animation.easeInOut(duration: dim)

    static let press: TimeInterval = 0.25
    static let pressing = Animation.easeInOut(duration: press)

    /// Anything appearing on or leaving the glass. One transition, so a lift mid-arrival reverses
    /// from the opacity reached and a dot never brightens by leaving.
    static let fading: AnyTransition = .asymmetric(
        insertion: .opacity.animation(.easeInOut(duration: arrival)),
        removal: .opacity.animation(.easeInOut(duration: departure)))

    /// A dot arriving or leaving: `fading`, except that a dot arriving already acknowledging a tap
    /// arrives lit, taking over from the fingers that made it.
    static func presence(acknowledging: Bool) -> AnyTransition {
        guard acknowledging else { return fading }
        return .asymmetric(
            insertion: .identity,
            removal: .opacity.animation(.easeInOut(duration: departure)))
    }

    // MARK: - Colour and place

    /// The one grey on the pad, shared by an unlit dot and `GuardedArea`'s hatching.
    static let grey = Color(nsColor: .systemGray)

    /// An unlit dot's opacity, so a contact that can no longer tap does not hold the eye. On the
    /// alpha, so it works over any background.
    private static let greyDrawsAt: CGFloat = 0.5

    /// A dot's colour: the user's accent when lit, grey when not. Resolved as the view draws, so
    /// a changed accent applies without a relaunch.
    static func colour(lit: Bool) -> Color {
        guard lit else { return grey.opacity(greyDrawsAt) }
        let raw = NSColor.controlAccentColor.usingColorSpace(.sRGB) ?? .systemBlue
        return Color(nsColor: raw.blended(withFraction: 0.14, of: .white) ?? raw)
    }

    var body: some View {
        ZStack {
            // Present only with a guard, so it fades in and out but a change of width redraws.
            if let palmGuard {
                GuardedArea(of: palmGuard).transition(Self.fading)
            }
            ForEach(dots) { dot in
                dot
                    .position(glass.place(dot.at))
                    .transition(Self.presence(acknowledging: dot.acknowledging != nil))
            }
        }
        .frame(width: glass.size.width, height: glass.size.height)
        .background(EmptyPad())
        .clipShape(EmptyPad.shape(across: glass.width))
        .environment(\.glass, glass)
    }
}

extension EnvironmentValues {
    @Entry var glass: Pad.Glass = .full
}
