import Foundation
import Recognition
import SwiftUI
import Trackpads

/// The live version of `Pad`: reads the monitor as it draws, so a page attaching mid-stream draws
/// what is on the glass. A window closing or a tap's acknowledgement ending is time passing with
/// nothing arriving to say so, so it sleeps until each and looks again: one wake-up apiece.
struct LivePad: View {
    let monitor: TrackpadMonitor
    let reported: Reported
    /// What the engine is judging by, for the one part the pad draws: the palm guard.
    let thresholds: Thresholds

    /// When the pad last looked at what was running out. Moved by the wake-ups alone: a report says
    /// nothing about a deadline arriving.
    @State private var now = Date()

    var body: some View {
        // Sorted, because the engine's order is its own and what the pad draws must not shuffle
        // with it.
        let glass = monitor.glass.sorted { $0.touch.value < $1.touch.value }
        let acknowledged = reported.rung(at: now)
            .filter { now.timeIntervalSince($0.at) < Pad.acknowledgesTapFor }

        return Pad(
            dots: Self.dots(
                glass, acknowledged, sizes: monitor.sizes, at: now, date: monitor.date(of:)),
            rings: Self.rings(acknowledged, sizes: monitor.sizes),
            palmGuard: thresholds.palmGuard)
            .task(id: Running(glass: glass, acknowledged: acknowledged)) {
                await lookAgain(at: deadlines(glass, acknowledged))
            }
    }

    // MARK: - What is on the glass

    /// The dots the pad draws: one per contact on the glass, and the newest settled tap's own. Not
    /// `private`, with every input passed in: a tap placed against unmeasured proportions lands in
    /// the wrong spot on a pad that still looks plausible.
    static func dots(
        _ glass: [Contact], _ acknowledged: [Reported.Rung],
        sizes: [TrackpadNumber: Size], at now: Date, date: (Instant) -> Date
    ) -> [Pad.Dot] {
        var dots = glass.compactMap { contact -> Pad.Dot? in
            guard let size = sizes[contact.trackpad] else { return nil }
            return Pad.Dot(
                id: Drawn.visit(contact), at: size.point(of: contact.position),
                lit: isLit(contact, at: now, date: date))
        }
        // Every tap still ringing is drawn, but only the newest marks dots: two nearly coincident
        // sets of dots read worse than one.
        if let newest = acknowledged.last, let size = sizes[newest.tap.trackpad] {
            // Left to right, so a mark stands for the same finger from one tap to the next: the
            // engine's order is landing order, which two taps need not agree on.
            dots += newest.tap.contacts.sorted { $0.position.x < $1.position.x }
                .enumerated().map { finger, contact in
                    // Members still: lit until their tap settled, so handed over grey they would
                    // blink dark.
                    Pad.Dot(
                        id: Drawn.mark(finger: finger), at: size.point(of: contact.position),
                        acknowledging: newest.at)
                }
        }
        return dots
    }

    static func rings(
        _ acknowledged: [Reported.Rung], sizes: [TrackpadNumber: Size]
    ) -> [Pad.Ring] {
        acknowledged.flatMap { heard -> [Pad.Ring] in
            // A tap on a trackpad nothing was drawn for has no proportions to place it against:
            // left out.
            guard let size = sizes[heard.tap.trackpad] else { return [] }
            return heard.tap.contacts.enumerated().map { finger, contact in
                Pad.Ring(
                    id: Shed(tap: heard.at, trackpad: heard.tap.trackpad, finger: finger),
                    at: size.point(of: contact.position))
            }
        }
    }

    /// Read against `now`, not the draw's moment, so the light changes when the wake-up says and a
    /// report arriving in between cannot move it.
    private static func isLit(_ contact: Contact, at now: Date, date: (Instant) -> Date) -> Bool {
        guard let expires = contact.expires else { return false }
        return now < Pad.dimStarts(before: date(expires))
    }

    // MARK: - Looking again when something runs out

    private func deadlines(_ glass: [Contact], _ acknowledged: [Reported.Rung]) -> [Date] {
        glass.compactMap(\.expires).map { Pad.dimStarts(before: monitor.date(of: $0)) }
            + acknowledged.map { $0.at.addingTimeInterval(Pad.acknowledgesTapFor) }
    }

    private func lookAgain(at deadlines: [Date]) async {
        for deadline in deadlines.sorted() {
            let wait = deadline.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            if Task.isCancelled { return }
            now = Date()
        }
    }

    /// What the pad is showing that will run out, named in the clock each was stamped in. Not the
    /// wake-up times: crossing clocks converts one unchanged window slightly differently on each
    /// report, and a wake-up re-armed on every report would never fire.
    private struct Running: Equatable {
        let windows: [Instant?]
        let taps: [Date]

        init(glass: [Contact], acknowledged: [Reported.Rung]) {
            windows = glass.map(\.expires)
            taps = acknowledged.map(\.at)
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

    /// Which ring is which: one tap on one trackpad, and one of its fingers. Named by the tap,
    /// unlike a mark, as every tap still travelling sheds its own. The trackpad too: taps from two
    /// pads can be stamped on one clock tick, and two rings under one name draw as one.
    private struct Shed: Hashable {
        let tap: Date
        let trackpad: TrackpadNumber
        let finger: Int
    }
}
