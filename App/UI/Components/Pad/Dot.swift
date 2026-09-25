import SwiftUI
import struct Recognition.Point

extension Pad {
    /// One dot on the glass: what the pad draws for one contact. A plain value, so a script can
    /// build one off the main actor.
    struct Dot: Identifiable, Equatable {
        /// What the caller calls this dot. Never a position: a finger that lifts and lands again
        /// must read as a new dot, and one that moves must not. Never the name of a dot still
        /// fading out either: that dot is brought back and moved, not replaced.
        let id: AnyHashable
        let at: Point
        /// Whether it can still be part of a tap, and until when for a stroke still in play.
        /// Membership, never a verdict: travel is judged only once a stroke settles.
        var light = Light.on
        /// The tap this dot is acknowledging. It squashes once and sheds a ring whenever this
        /// becomes a different tap, including on its first appearance, which is how a settled tap's
        /// marks take over from the fingers that made it. Singular: taps overlap, and a dot cannot
        /// be squashed twice.
        var acknowledging: AnyHashable?
        /// Whether the finger is pressing: a solid disc, a little smaller.
        var pressed = false
        /// Where this dot travelled from, if it did: it slides from there to `at` wearing a tail.
        /// Handed in, never inferred: a live dot moves whenever a finger does, and none of that is
        /// a travel.
        var from: Point?

        /// A dot's light: out, on while the dot is there, or on until an instant the caller already
        /// knows. The instant, not a flag: the pad puts the light out itself, half a fade before
        /// it, so no caller keeps a clock. Handed the same instant again, the pad simply waits for
        /// it again.
        enum Light: Equatable {
            case out
            case on
            case until(Date)
        }

        /// One of the three looks a dot has. The ring reads the border's own opacity.
        struct Ink {
            /// How far the fill reaches, as a share of the radius. It must reach the border's inner
            /// edge, not its centreline, or an unlit gap makes the dot read as a bullseye.
            let fillReach: CGFloat
            let fill: CGFloat
            let border: CGFloat
            let scale: CGFloat

            static let borderWidthFactor: CGFloat = 0.27

            static let rest = Ink(fillReach: 0.88, fill: 0.30, border: 0.68, scale: 1)
            static let squashed = Ink(
                fillReach: rest.fillReach, fill: rest.fill + 0.36, border: rest.border, scale: 0.74)
            static let pressed = Ink(fillReach: 1, fill: 0.84, border: 0, scale: 0.93)
        }
    }
}

extension Pad.Dot: View {
    var body: some View {
        Lit(by: light) { lit in
            Struck(by: acknowledging, at: at) { squashed in
                // A press outranks a squash; the two never coincide.
                let ink = pressed ? Ink.pressed : squashed ? Ink.squashed : Ink.rest
                Travelled(from: from, to: at, behind: Pad.radius * ink.scale) {
                    Disc(ink: ink, colour: Pad.colour(lit: lit))
                        .animation(Pad.pressing, value: pressed)
                }
            }
        }
    }
}

private struct Disc: View {
    let ink: Pad.Dot.Ink
    let colour: Color

    var body: some View {
        ZStack {
            Circle()
                .fill(colour)
                .opacity(ink.fill)
                .frame(width: Pad.radius * 2 * ink.fillReach, height: Pad.radius * 2 * ink.fillReach)
            Circle()
                .stroke(colour, lineWidth: Pad.radius * Pad.Dot.Ink.borderWidthFactor)
                .opacity(ink.border)
                .frame(width: Pad.radius * 2, height: Pad.radius * 2)
        }
        .scaleEffect(ink.scale)
    }
}

/// The dot lit by its light: hands the content whether the light is on, and puts it out on time. A
/// light with an end sleeps until half a fade before it, then dims: a sleep survives being
/// re-armed, where a delayed colour animation armed twice does not hold the colour it was leaving.
private struct Lit<Content: View>: View {
    let light: Pad.Dot.Light
    @ViewBuilder let content: (_ lit: Bool) -> Content

    @State private var lit = true

    init(by light: Pad.Dot.Light, @ViewBuilder content: @escaping (_ lit: Bool) -> Content) {
        self.light = light
        self.content = content
    }

    var body: some View {
        content(lit)
            .task(id: light) {
                switch light {
                case .on:
                    withAnimation(Pad.dimming) { lit = true }
                case .out:
                    withAnimation(Pad.dimming) { lit = false }
                case .until(let closes):
                    let wait = Pad.dimStarts(before: closes).timeIntervalSinceNow
                    if wait > 0 {
                        withAnimation(Pad.dimming) { lit = true }
                        try? await Task.sleep(for: .seconds(wait))
                        if Task.isCancelled { return }
                    }
                    withAnimation(Pad.dimming) { lit = false }
                }
            }
    }
}
