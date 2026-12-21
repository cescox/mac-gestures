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
        /// Whether what its hand does next can still make a gesture, and until when if it times
        /// out.
        var light = Light.on
        var acknowledging: Acknowledging?
        var pressed = false
        /// How this dot travelled to `at`, if it did: it slides along the route wearing a tail.
        /// Handed in, never inferred: a live dot moves whenever a finger does, and none of that is
        /// a travel.
        var route: Pad.Travel.Route?
        /// Whether the hand has landed again since its tap was over. Set by the pad, never a
        /// caller.
        var givingWay = false

        enum Acknowledging: Equatable {
            /// A tap or a click heard at that instant. Set by the pad, never by a caller.
            case tap(at: Date)
            /// A swipe made at that instant: the dot stays lit a moment from it. No ring.
            case swipe(at: Date)

            var tap: Date? {
                guard case let .tap(at) = self else { return nil }
                return at
            }
        }

        nonisolated static let press: TimeInterval = 0.25
        static let pressing = Animation.easeInOut(duration: press)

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
        Lit(by: shownLight) { lit in
            Struck(by: acknowledging?.tap) { squashed in
                // A press outranks a squash; the two never coincide.
                let ink = pressed ? Ink.pressed : squashed ? Ink.squashed : Ink.rest
                let colour = Pad.colour(lit: lit)
                Travelled(route: route, to: at, behind: Pad.radius * ink.scale, colour: colour) {
                    Disc(ink: ink, colour: colour)
                        .animation(Self.pressing, value: pressed)
                }
            }
        }
        .opacity(givingWay ? 0 : 1)
        .animation(.easeInOut(duration: Pad.arrival), value: givingWay)
    }

    private var shownLight: Light {
        guard case let .swipe(at) = acknowledging else { return light }
        return light.held(until: at.addingTimeInterval(Light.afterASwipe))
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
