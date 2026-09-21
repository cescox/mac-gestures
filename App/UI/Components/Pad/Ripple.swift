import SwiftUI
import struct Recognition.Point

/// Everything a tap sets moving: the dot's squash and flare, and the ring the tap sheds. One
/// `duration` scales the whole motion, so a faster ripple keeps its shape.
enum Ripple {
    /// One whole squash, rebound and shed; the ring lives exactly this long.
    static let duration: TimeInterval = 0.24
    /// How long a tap holds at full brightness after the rebound, so it is seen to have fired.
    private static let dwell: TimeInterval = 0.35
    /// How long a tap stays at full brightness: the ripple, then the dwell. The fade after is the
    /// pad's.
    static let acknowledgement: TimeInterval = duration + dwell

    /// The dot is at its smallest here. The size change is over early, so taps can overlap.
    private static let squashEnd = 0.12
    private static let reboundEnd = 0.33

    /// Down to the squashed look; the flare rides the same animation so fill and size stay
    /// together.
    static let squashing = Animation.easeInOut(duration: duration * squashEnd)
    static let rebounding = Animation.easeOut(duration: duration * (reboundEnd - squashEnd))

    /// The ring's whole flight. It leaves at the moment of impact, never off the rebound: a tap
    /// must be one onset the eye can count, and a delayed ring would space the onsets of fast
    /// double taps evenly and stop them reading as two taps.
    static let flying = Animation.easeOut(duration: duration)
    /// The ring's fade over the same flight. A ring dies with the ripple, so there is nothing to
    /// dim it in step with.
    static let dying = Animation.linear(duration: duration)
}

/// The dot struck by its taps: hands the content whether it is squashed, and draws the rings it has
/// shed, each where the dot was when struck.
struct Struck<Content: View>: View {
    /// The tap the dot is acknowledging, if any. A change sheds a ring and squashes the content.
    let acknowledging: AnyHashable?
    let at: Point
    @ViewBuilder let content: (_ squashed: Bool) -> Content

    /// True from a tap's strike until the rebound is over; one flag keeps size and flare in step.
    @State private var squashed = false
    /// The taps that have struck this dot and whose rings have not yet died, oldest first. A list:
    /// taps can arrive faster than a ring dies, and none replaces another.
    @State private var strikes: [Strike] = []
    @Environment(\.glass) private var glass

    init(
        by acknowledging: AnyHashable?, at: Point,
        @ViewBuilder content: @escaping (_ squashed: Bool) -> Content
    ) {
        self.acknowledging = acknowledging
        self.at = at
        self.content = content
    }

    var body: some View {
        ZStack {
            content(squashed)
            // Beside the squash, not inside it: a ring leaves the dot's resting edge and does not
            // shrink.
            ForEach(strikes) { strike in
                Ring().offset(offset(from: at, to: strike.at))
            }
        }
        // Also on arrival: a settled tap's own marks are born acknowledging.
        .task(id: acknowledging) {
            guard acknowledging != nil else { return }
            // Dead rings are dropped as the next is shed, so no timer per ring needs cancelling.
            let now = Date()
            strikes.removeAll { now.timeIntervalSince($0.when) >= Ripple.duration }
            strikes.append(Strike(at: at, when: now))
            withAnimation(Ripple.squashing) {
                squashed = true
            } completion: {
                withAnimation(Ripple.rebounding) { squashed = false }
            }
        }
    }

    /// Where a ring is drawn relative to its dot, in the pad's points: whatever the dot has moved
    /// since is undone.
    private func offset(from dot: Point, to ring: Point) -> CGSize {
        let ring = glass.place(ring), dot = glass.place(dot)
        return CGSize(width: ring.x - dot.x, height: ring.y - dot.y)
    }

    private struct Strike: Identifiable {
        let at: Point
        let when: Date
        var id: Date { when }
    }
}

/// The ring a tap sheds, out from the dot's resting edge rather than its squashed one: starting
/// inside the border would pop the ring in, and the eye counts a pop as a further tap. Its opacity
/// reads the dot's border, so the two cannot be set apart.
private struct Ring: View {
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
            .animation(Ripple.flying, value: flown)
            .opacity(flown ? 0 : Pad.Dot.Ink.rest.border)
            .animation(Ripple.dying, value: flown)
            .blur(radius: Pad.radius * Self.softness)
            .onAppear { flown = true }
    }
}
