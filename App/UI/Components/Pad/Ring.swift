import SwiftUI
import struct Recognition.Point

extension Pad {
    /// The ring a tap sheds for one member: which tap and dot it is, and where. Out from the dot's
    /// resting edge, not its squashed one: starting inside the border would pop the ring into
    /// existence, which the eye counts as a further tap. It reads the dot's border for its opacity.
    struct Ring: Identifiable, Equatable {
        struct ID: Hashable {
            let tap: Date
            let dot: AnyHashable
        }
        let id: ID
        let at: Point
    }
}

extension Pad.Ring: View {
    var body: some View {
        Flight()
    }
}

private struct Flight: View {
    private static let width: CGFloat = 1.1
    private static let reach: CGFloat = 1.95
    /// Blur, as a fraction of the dot's radius. Applied over the ring's travel, so it does not
    /// soften as it widens.
    private static let softness: CGFloat = 0.10

    @State private var flown = false

    var body: some View {
        Circle()
            .stroke(
                Pad.colour(lit: true),
                lineWidth: Pad.radius * Pad.Dot.Ink.borderWidthFactor * Self.width)
            .frame(width: Pad.radius * 2, height: Pad.radius * 2)
            .scaleEffect(flown ? Self.reach : 1)
            .animation(Pad.Ripple.flying, value: flown)
            .opacity(flown ? 0 : Pad.Dot.Ink.rest.border)
            .animation(Pad.Ripple.dying, value: flown)
            .blur(radius: Pad.radius * Self.softness)
            .onAppear { flown = true }
    }
}
