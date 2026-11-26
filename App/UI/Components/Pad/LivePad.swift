import Foundation
import Recognition
import SwiftUI
import Trackpads

/// The live version of `Pad`: reads the monitor as it draws, so a page attaching mid-stream draws
/// what is on the glass. It decides nothing.
struct LivePad: View {
    let palmGuard: PalmGuard?
    var glass: Pad.Glass = .full

    @Environment(TrackpadMonitor.self) private var monitor
    @Environment(GestureHistory.self) private var history

    /// What the pad showed as its window went out of sight, or nil. Held so a pad nobody sees
    /// observes nothing.
    @State private var held: Shown?

    var body: some View {
        let shown = held ?? current
        Pad(
            dots: shown.dots, acknowledgements: shown.acknowledgements, palmGuard: palmGuard,
            glass: glass)
            .onWindowVisibilityChange { isVisible in
                if !isVisible {
                    held = held ?? current
                } else if held != nil {
                    // Back in sight, the pad shows the glass as it is now; what moved meanwhile is
                    // not replayed.
                    var now = Transaction()
                    now.disablesAnimations = true
                    withTransaction(now) { held = nil }
                }
            }
    }

    private struct Shown {
        let dots: [Pad.Dot]
        let acknowledgements: [Pad.Acknowledgement]
    }

    private var current: Shown {
        Shown(
            dots: Self.dots(monitor.strokes, date: monitor.date(of:)),
            acknowledgements: history.recent.compactMap { event, heard in
                Self.acknowledgement(of: event, heard: heard, lastLanding: monitor.lastLanding(on:))
            })
    }

    // MARK: - What is on the glass

    /// The dots the pad draws: one per contact. None gives way: a finger reported gone a moment ago
    /// is still handed over, as its touch often returns within a dropout interval. Not `private`,
    /// with every input passed in, so tests can catch a dot placed against the wrong proportions.
    static func dots(_ glass: [Stroke], date: (Instant) -> Date) -> [Pad.Dot] {
        glass.flatMap { stroke in
            let light = light(of: stroke.chance, date: date)
            let swiped = stroke.crossed.map { Pad.Dot.Acknowledging.swipe(at: date($0)) }
            return stroke.contacts.map { contact in
                Pad.Dot(
                    id: contact.id, at: point(of: contact), light: light, acknowledging: swiped,
                    pressed: contact.held)
            }
        }
    }

    /// Whether a finger has landed on that trackpad since the tap or click was over. Anywhere,
    /// whichever finger: the stream cannot say which. Read off the engine's last landing, never its
    /// strokes: those leave the glass early and the tap's dots would come back.
    private static func givesWay(
        on trackpad: TrackpadNumber, after over: Instant, lastLanding: (TrackpadNumber) -> Instant?
    ) -> Bool {
        lastLanding(trackpad).map { $0 > over } ?? false
    }

    /// A tap or a click the engine answered, as the pad acknowledges it; nil for any other event.
    /// One instant for every member: the tap's last lift, or the click's release.
    static func acknowledgement(
        of event: GestureEvent, heard: Date, lastLanding: (TrackpadNumber) -> Instant?
    ) -> Pad.Acknowledgement? {
        let members: [Contact]
        let over: Instant
        switch event {
        case let .tapped(stroke, at): (members, over) = (stroke.contacts, stroke.lifted ?? at)
        case let .clicked(contacts, at): (members, over) = (contacts, at)
        case .strayed, .fired, .began, .moved, .ended: return nil
        }
        return Pad.Acknowledgement(
            members: members.map { member in
                Pad.Acknowledgement.Member(
                    id: member.id, at: point(of: member),
                    givingWay: givesWay(on: member.trackpad, after: over, lastLanding: lastLanding))
            },
            heard: heard)
    }

    private static func light(of chance: Stroke.Chance, date: (Instant) -> Date) -> Pad.Dot.Light {
        switch chance {
        case .open: .on
        case let .closes(at): .until(date(at))
        case .closed: .out
        }
    }

    private static func point(of contact: Contact) -> Point {
        contact.size.point(of: contact.position)
    }
}
