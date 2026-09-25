import Foundation
import Recognition
import SwiftUI
import Trackpads

/// The live version of `Pad`: reads the monitor as it draws, so a page attaching mid-stream shows
/// what is on the glass. The one thing a draw cannot know is when a shown tap stops being
/// acknowledged, so this sleeps until then: one wake-up per tap.
struct LivePad: View {
    let palmGuard: PalmGuard?
    var glass: Pad.Glass = .full

    @Environment(TrackpadMonitor.self) private var monitor
    @Environment(Outcomes.self) private var outcomes

    /// When the pad last checked which taps had run out; only the wake-ups move it.
    @State private var now = Date()

    var body: some View {
        let acknowledged = outcomes.taps(at: now)
            .filter { now.timeIntervalSince($0.at) < Pad.acknowledgement }

        return Pad(
            dots: Self.dots(monitor.glass, acknowledged, date: monitor.date(of:)),
            palmGuard: palmGuard, glass: glass)
            .task(id: acknowledged.map(\.at)) {
                await lookAgain(
                    at: acknowledged.map { $0.at.addingTimeInterval(Pad.acknowledgement) })
            }
    }

    // MARK: - What is on the glass

    /// The dots the pad draws: one per contact on the glass, and the newest settled tap's own.
    /// Not `private`, every input passed in: a dot placed against the wrong proportions still looks
    /// plausible.
    static func dots(
        _ glass: [Stroke], _ acknowledged: [Outcomes.HeardTap], date: (Instant) -> Date
    ) -> [Pad.Dot] {
        var dots = glass.flatMap { stroke in
            // Once per stroke: its members share the window, so they light and dim together.
            let light = stroke.tapWindowCloses.map { Pad.Dot.Light.until(date($0)) } ?? .out
            return stroke.contacts.map { contact in
                Pad.Dot(id: Drawn.visit(contact), at: point(of: contact), light: light)
            }
        }
        // Only the newest tap marks dots: two nearly coincident sets read worse than one.
        if let newest = acknowledged.last {
            // Left to right, so a mark stands for the same finger from one tap to the next: the
            // engine's order is landing order, which two taps need not agree on.
            dots += newest.tap.contacts.sorted { $0.position.x < $1.position.x }
                .enumerated().map { finger, contact in
                    // Members still: lit until their tap settled, so handed over grey they would
                    // blink dark.
                    Pad.Dot(
                        id: Drawn.mark(finger: finger), at: point(of: contact),
                        acknowledging: newest.at)
                }
        }
        return dots
    }

    private static func point(of contact: Contact) -> Point {
        contact.size.point(of: contact.position)
    }

    // MARK: - Looking again when a tap runs out

    private func lookAgain(at deadlines: [Date]) async {
        for deadline in deadlines.sorted() {
            let wait = deadline.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if Task.isCancelled { return }
            now = Date()
        }
    }

    private enum Drawn: Hashable {
        /// One visit to the glass. The touch alone will not do: a finger that lifts and lands again
        /// keeps its number, so the returning finger would reclaim the ghost of its previous life,
        /// brightening it and dragging it to the new spot. Every double tap does this.
        case visit(Touch, landed: TimeInterval)
        /// Named by which finger it is, never by which tap: a newer tap takes the marks over, where
        /// naming by tap would leave the previous tap's ghost fading where it stood.
        case mark(finger: Int)

        static func visit(_ contact: Contact) -> Self {
            // Seconds, not `Instant`, which is deliberately not `Hashable` so it is never compared
            // with a bare number.
            .visit(contact.touch, landed: contact.landed.value)
        }
    }
}
