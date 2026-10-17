import SwiftUI

extension Pad {
    /// Everything a tap sets moving: the dot's squash and flare, and the ring the tap sheds. One
    /// `duration` scales the whole motion, so a faster ripple keeps its shape.
    enum Ripple {
        /// One whole squash, rebound and shed. The pad keeps the spent ring until `acknowledgement`
        /// ends.
        static let duration: TimeInterval = 0.24
        /// How long a tap holds at full brightness after the rebound, so it is seen to have fired.
        private static let dwell: TimeInterval = 0.35
        static let acknowledgement: TimeInterval = duration + dwell

        /// The dot is at its smallest here. The size change is over early, so taps can overlap.
        private static let squashEnd = 0.12
        private static let reboundEnd = 0.33

        /// Down to the squashed look; the flare rides the same animation so fill and size stay
        /// together.
        static let squashing = Animation.easeInOut(duration: duration * squashEnd)
        static let rebounding = Animation.easeOut(duration: duration * (reboundEnd - squashEnd))

        /// The ring's whole flight. It leaves at the moment of impact, never off the rebound: a tap
        /// must be one onset the eye can count, and real double taps land close enough that a
        /// delayed ring would space four onsets evenly and stop reading as two taps.
        static let flying = Animation.easeOut(duration: duration)
        static let dying = Animation.linear(duration: duration)
    }
}

extension Pad.Dot {
    struct Struck<Content: View>: View {
        let tap: Date?
        @ViewBuilder let content: (_ squashed: Bool) -> Content

        @State private var squashed = false

        init(by tap: Date?, @ViewBuilder content: @escaping (_ squashed: Bool) -> Content) {
            self.tap = tap
            self.content = content
        }

        var body: some View {
            content(squashed)
                // Also on arrival: a dot handed over already acknowledging a tap has no earlier one
                // to differ from.
                .task(id: tap) {
                    guard tap != nil else { return }
                    withAnimation(Pad.Ripple.squashing) {
                        squashed = true
                    } completion: {
                        withAnimation(Pad.Ripple.rebounding) { squashed = false }
                    }
                }
        }
    }
}
