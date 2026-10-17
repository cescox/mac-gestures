import AppKit
import Recognition
import SwiftUI

/// The trackpad's glass, and a dot for each contact on it.
///
/// The caller says what is there; how it looks and moves is the pad's alone, so the live pad and
/// a demonstration can never draw the same event two ways. A tap or click is handed in as one
/// `Acknowledgement`, and the squash, ring and held light all follow from it.
///
/// Nothing is drawn per frame except a sliding dot's tail: every other change is handed to Core
/// Animation, so a pad nobody sees costs nothing. No dot is drawn by what a contact is — thumb,
/// palm or resting finger.
struct Pad: View {
    let dots: [Dot]
    /// Recent taps and clicks, oldest first. Each is drawn for `Ripple.acknowledgement` from
    /// when it was heard, however long the caller keeps it.
    let acknowledgements: [Acknowledgement]
    /// The engine's palm guard, or nil while it is off.
    let palmGuard: PalmGuard?
    let glass: Glass

    /// When the pad last checked which acknowledgements had run out. Only its own wake-up moves
    /// it: nothing arriving says a tap is over.
    @State private var now = Date()

    init(
        dots: [Dot], acknowledgements: [Acknowledgement], palmGuard: PalmGuard?, glass: Glass
    ) {
        self.dots = dots
        self.acknowledgements = acknowledgements
        self.palmGuard = palmGuard
        self.glass = glass
    }

    // MARK: - Sizes

    /// The glass a pad draws on: its width, and where a normalised point lands on it. A dot is
    /// the same size on every glass, as in macOS's own demonstration pane. Passed through the
    /// environment, so a `Dot` stays a plain value a script can build off the main actor.
    struct Glass: Equatable {
        static let full = Glass(width: 380)

        /// The glass a demonstration, and any live pad beside one, is drawn on.
        static let demonstration = Glass(width: 280)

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
    }

    /// In points, not a fraction of the glass, so a dot is the same size on every glass.
    static let radius: CGFloat = 19

    /// A Magic Trackpad's proportions. Several trackpads can be attached at once, so the pad
    /// pictures none in particular: following whichever spoke last would resize it as the hand
    /// moved between them.
    nonisolated static let reservedProportions = Size(millimetresWide: 156, high: 110)

    // MARK: - Durations, and the curves they are run on

    /// How long a dot takes to fade in. It has to finish inside the tap window, a slider this is
    /// not, so it sits at the quick end of what still reads as an arrival; much quicker and a
    /// landing reads as a pop.
    nonisolated static let arrival: TimeInterval = 0.10

    /// How long a dot takes to fade out, slower than it arrives. A dot giving way to a new
    /// landing uses `Dot.givingWay` instead.
    nonisolated static let departure: TimeInterval = 0.28

    /// Anything appearing on or leaving the glass. One transition, so a lift mid-arrival reverses
    /// from the opacity reached and a dot never brightens by leaving.
    static let fading: AnyTransition = .asymmetric(
        insertion: .opacity.animation(.easeInOut(duration: arrival)),
        removal: .opacity.animation(.easeInOut(duration: departure)))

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
            ForEach(Self.drawn(dots, acknowledging: acknowledgements, at: now)) { dot in
                dot
                    .position(glass.place(dot.at))
                    .transition(Self.fading)
            }
            // Apart from the dots: a ring stays where the tap struck, wherever the finger goes.
            ForEach(Self.rings(of: acknowledgements, at: now)) { ring in
                ring.position(glass.place(ring.at))
            }
        }
        // One wake-up per acknowledgement ending. A loop, because the input does not change as
        // they run out, so nothing else would start the next wake-up.
        .task(id: acknowledgements.map(\.heard)) {
            for end in acknowledgements.map(\.ends).filter({ $0 > now }).sorted() {
                let wait = end.timeIntervalSinceNow
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                if Task.isCancelled { return }
                // The instant it ran out, not the wall clock, which can step back during the sleep.
                now = end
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

extension View {
    /// A pad drawn on `drawn` and scaled whole to `shown`, so its dots keep their proportion to
    /// the glass.
    func scaled(from drawn: Pad.Glass, to shown: Pad.Glass) -> some View {
        frame(width: drawn.size.width, height: drawn.size.height)
            .scaleEffect(shown.width / drawn.width)
            .frame(width: shown.size.width, height: shown.size.height)
    }
}
