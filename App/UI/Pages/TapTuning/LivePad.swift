import Foundation
import Recognition
import SwiftUI
import Trackpads

/// The live version of `Pad`: reads the monitor as it draws, so a page attaching mid-stream draws
/// what is on the glass.
struct LivePad: View {
    let monitor: TrackpadMonitor
    let reported: Reported

    @State private var producer = Producer()

    var body: some View {
        Pad {
            producer.moment(
                at: $0, glass: monitor.glass, sizes: monitor.sizes,
                rung: reported.rung(at: $0), date: monitor.date(of:)
            )
        }
    }
}

/// Turns what is on the glass into the moment `Pad` draws. It holds only where each dot was last
/// painted, so a departure fades from where the eye left it. Whether a finger is still there is the
/// engine's to say, in `glass`: a hold of its own would give a contact a second lifetime of a
/// guessed length.
@MainActor
final class Producer {
    private struct Drawn {
        /// Where the dot actually went on screen: the stream reports faster than the pad redraws,
        /// so the engine's newer position may never have been shown.
        let position: Point
        /// In the reader's clock, converted once so the fade-in does not re-cross it every draw.
        let landed: Date
        /// When this dot's group stops being able to tap, in the reader's clock; nil if it never
        /// was in one. An instant, not a colour: a held dot keeps counting down, and a departure
        /// leaves from where the countdown had reached, so a dot never brightens on its way out.
        let expires: Date?
    }

    private struct Departed {
        let dot: Drawn
        let lifted: Date
    }

    /// Two collections, and they may not become one: a finger lifting and landing again within the
    /// retention window would, in one map keyed on the touch, evict the ghost of its own previous
    /// life mid-fade. A dropout never reaches `departed`: the engine reports it as still on the
    /// glass.
    private var drawn: [Touch: Drawn] = [:]
    private var departed: [Touch: Departed] = [:]

    /// The light comes from `expires` and nothing else: lit while a contact has one, out when it
    /// has none.
    func moment(
        at now: Date, glass: [Contact], sizes: [TrackpadNumber: Size],
        rung: [Reported.Rung], date: (Instant) -> Date
    ) -> Pad.Moment {
        let onGlass = Set(glass.map(\.touch))
        var dots: [Pad.Moment.Dot] = []

        // Off the glass is gone: the engine reports every contact it has not concluded has left, so
        // what is missing is not coming back, and a lift, which ends a membership unannounced,
        // fades here.
        for (touch, last) in drawn where !onGlass.contains(touch) {
            departed[touch] = Departed(dot: last, lifted: now)
            drawn[touch] = nil
        }
        // Kept for exactly as long as it is drawn: a figure of this file's own could hold an
        // invisible entry, or fall behind a longer fade unnoticed.
        departed = departed.filter { now.timeIntervalSince($0.value.lifted) < Pad.fadeOut }

        for contact in glass {
            guard let size = sizes[contact.trackpad] else { continue }
            let position = size.point(of: contact.position)
            let landed = drawn[contact.touch]?.landed ?? date(contact.landed)

            let expires = contact.expires.map(date)
            drawn[contact.touch] = Drawn(position: position, landed: landed, expires: expires)

            dots.append(Pad.Moment.Dot(
                position: position,
                presence: .landed(since: now.timeIntervalSince(landed)),
                tapAge: nil,
                membership: Self.membership(closing: expires, at: now)
            ))
        }

        // Sorted by touch: a dictionary's order differs between runs and what the pad draws must
        // not.
        for (_, departure) in departed.sorted(by: { $0.key.value < $1.key.value }) {
            let since = now.timeIntervalSince(departure.lifted)
            dots.append(Pad.Moment.Dot(
                position: departure.dot.position,
                // A lift before the fade-in completes leaves from the opacity the arrival reached:
                // a dot never brightens by leaving.
                presence: .lifted(
                    since: since, after: departure.lifted.timeIntervalSince(departure.dot.landed)
                ),
                tapAge: nil,
                membership: Self.ending(departure, since: since)
            ))
        }

        // Every ring still travelling is drawn, but only the newest marks dots: two nearly
        // coincident sets of dots read worse than one.
        let taps = rung.compactMap { heard -> Pad.Moment.Tap? in
            guard let size = sizes[heard.tap.trackpad] else { return nil }
            return Pad.Moment.Tap(
                positions: heard.tap.contacts.map { size.point(of: $0.position) },
                age: now.timeIntervalSince(heard.at)
            )
        }
        if let newest = taps.last {
            dots += newest.positions.map {
                // Members still: lit until their tap settled, and handed over grey they would blink
                // dark for a frame.
                Pad.Moment.Dot(
                    position: $0, presence: .lifted(since: newest.age, after: .infinity),
                    tapAge: newest.age, membership: .member(closesIn: .infinity)
                )
            }
        }

        // Never a touched trackpad's own shape: several can be attached, and none is the one to
        // pick.
        return Pad.Moment(dots: dots, taps: taps, proportions: nil)
    }

    private static func membership(
        closing expires: Date?, at now: Date
    ) -> Pad.Moment.Dot.Membership {
        guard let expires else { return .out }
        return .member(closesIn: expires.timeIntervalSince(now))
    }

    /// How a departed dot's light dies, from whatever its countdown had left when the finger went.
    /// Not guarded against a closed window: a negative reading is how far past it went, which the
    /// pad's curve reads as grey.
    private static func ending(
        _ departure: Departed, since: TimeInterval
    ) -> Pad.Moment.Dot.Membership {
        guard let expires = departure.dot.expires else { return .out }
        return .ended(closingFrom: expires.timeIntervalSince(departure.lifted), since: since)
    }
}
