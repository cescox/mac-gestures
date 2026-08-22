import Foundation
import Frames
import Recogniser
import SwiftUI
import TrackpadMonitor

/// The live version of `Pad`: attaches to a `TrackpadMonitor` while on screen and draws what it
/// hears. Unsubscribes in `Subscription`'s `deinit`, because closing the window tears the view
/// graph down without calling `.onDisappear`.
struct LivePad: View {
    let monitor: TrackpadMonitor

    @State private var producer = Producer()
    @State private var subscription: Subscription?

    var body: some View {
        // Candidacy is pulled at draw time, not pushed and cached: a page attaching mid-stream then
        // reads the current value.
        Pad { producer.moment(at: $0, candidates: monitor.candidates) }
        .onAppear {
            let token = monitor.subscribe(
                frame: producer.ingest,
                // Both invalidate every contact number in flight: a contact still down at a disable
                // would reappear under a fresh number, and its old visit would never depart.
                notice: {
                    switch $0 {
                    case .trackpadsForgotten, .tapReenabled: producer.reset()
                    case .departuresUnwatched: break
                    }
                },
                recognition: producer.ingest
            )
            subscription = Subscription(monitor: monitor, token: token)
        }
        .onDisappear {
            subscription = nil
        }
    }
}

/// Unsubscribes in `deinit`, which runs even when `.onDisappear` does not.
@MainActor
private final class Subscription {
    private let monitor: TrackpadMonitor
    private let token: TrackpadMonitor.Token

    init(monitor: TrackpadMonitor, token: TrackpadMonitor.Token) {
        self.monitor = monitor
        self.token = token
    }

    // Nonisolated: `deinit` cannot run on the main actor, so a `Task` hops back for the one call
    // that needs it.
    deinit {
        let monitor = monitor
        let token = token
        Task { @MainActor in monitor.unsubscribe(token) }
    }
}

/// Turns the live trackpad stream into the moment `Pad` draws: one `Visit` per contact, plus the
/// accepted taps still playing, frozen where their dots were last drawn. Frozen here so `Pad` stays
/// a pure function of one moment. Not `private`: the rules are decided across draws, so a test
/// hands it frames from elsewhere.
@MainActor
final class Producer {
    private struct Acknowledgement {
        let positions: [Point]
        let startedAt: Date
    }

    /// One contact's visit to the glass, pruned as one thing on `lastSeenAt`. Down is not having a
    /// `departedAt`, so a contact cannot be both down and departing. Positions are written only
    /// while down, so a departed dot fades from where the finger left it.
    private struct Visit {
        /// As of the contact's last `.down` report; the stream can run faster than the pad redraws.
        var position: Point
        /// As of the last moment actually drawn: `position` can be a step ahead of what the eye
        /// saw, and freezing from it would start an acknowledgement or fade at a spot never
        /// painted.
        var lastDrawn: Point?
        let landedAt: Date
        var departedAt: Date?
        var lastSeenAt: Date
        /// What the last draw concluded, nil before any. Kept because the pull alone cannot say
        /// whether the dot was ever lit, when the light went out, or whether the window's close put
        /// it out.
        var membership: Membership?
    }

    /// Decided monotonically: a member can stop and nothing comes back, since a contact lands once
    /// and joins at most one cohort.
    private enum Membership {
        /// Whose window closes at `until`, kept so the ending can tell what caused it.
        case member(until: Date)
        case ended(at: Date)
        /// Its own case, not `ended`: the light has already died into the close and must not play
        /// again from full colour.
        case timedOut
        case never
    }

    /// How long a visit stays reachable after the contact was last mentioned, in case it proves to
    /// be an accepted tap's member. A cohort is judged only once every member has lifted, so early
    /// lifters must outlast several frames or they miss the ripple. Generous rather than the
    /// recogniser's own tap window, which is user-adjustable and not a producer's business.
    private static let retention: TimeInterval = 1.0

    private var visits: [ContactNumber: Visit] = [:]
    /// Accepted taps still playing, oldest first. All shed rings; only the newest marks dots: two
    /// sets of nearly coincident dots would show, but dropping the older tap would cut its
    /// travelling ring short.
    private var acknowledgements: [Acknowledgement] = []
    private var proportions: Size?

    /// Runs ahead of the recognition for the same frame: a tap is reported only after its members
    /// lift, and their last-down positions must already be here to freeze. `TrackpadMonitor`
    /// guarantees the order.
    func ingest(_ frame: Frame) {
        let now = Date()
        // Pruned by how long ago the contact was last mentioned, never by whether it is down: a
        // lifted contact stays reachable for `retention`.
        visits = visits.filter { now.timeIntervalSince($0.value.lastSeenAt) < Self.retention }

        proportions = frame.size
        for contact in frame.contacts {
            switch contact.phase {
            case .down:
                if var visit = visits[contact.number], visit.departedAt == nil {
                    visit.position = contact.position
                    visit.lastSeenAt = now
                    visits[contact.number] = visit
                } else {
                    // A number the sensor hands out again is a new finger, not the old one still
                    // fading: its visit starts over whole.
                    visits[contact.number] = Visit(
                        position: contact.position, lastDrawn: nil,
                        landedAt: now, departedAt: nil, lastSeenAt: now, membership: nil)
                }
            case .lifted:
                guard var visit = visits[contact.number] else { break }
                if visit.departedAt == nil { visit.departedAt = now }
                visit.lastSeenAt = now
                visits[contact.number] = visit
            }
        }
        // Dropped on this class's own `retention`: how long a tap is worth drawing is the pad's
        // business.
        acknowledgements.removeAll { now.timeIntervalSince($0.startedAt) >= Self.retention }
    }

    /// Only an accepted tap leaves anything behind; a refused tap's members fade the ordinary way.
    /// Freezes from `lastDrawn`, not `position`, so the acknowledgement starts where the eye left
    /// off. Joins acknowledgements still playing: their rings are still travelling.
    func ingest(_ recognition: Recognition) {
        guard case let .tapAccepted(_, members) = recognition.outcome else { return }
        let positions = members.compactMap { visits[$0].map { $0.lastDrawn ?? $0.position } }
        guard !positions.isEmpty else { return }
        // The members' visits end here: the acknowledgement owns the rest of their life, or the
        // tap's dots and their departing dots would both draw.
        for member in members { visits.removeValue(forKey: member) }
        acknowledgements.append(Acknowledgement(positions: positions, startedAt: Date()))
    }

    /// Every number this tracks was just invalidated: they come back, but never for the same
    /// contact. `proportions` stays: it is nearly always the same hardware returning, so the
    /// rectangle keeps its shape, and a differently shaped trackpad corrects it with its first
    /// frame.
    func reset() {
        visits.removeAll()
        acknowledgements.removeAll()
    }

    /// What `Pad` should draw at `now`; the one place `lastDrawn` is written. Two dots at one place
    /// must never reach the pad: a visit cannot be down and departed at once, and an acknowledged
    /// member's visit is gone. `candidates` is the engine's answer, handed in because a cohort's
    /// window runs from when the group opened, which no age kept here could stand in for.
    func moment(at now: Date, candidates: [ContactNumber: Date]) -> Pad.Moment {
        var dots: [Pad.Moment.Dot] = []

        for (number, visit) in visits {
            // Absent from the candidates at first drawing means never in the cohort: it must not
            // fade from a colour it never had. A membership ending within a frame of its close
            // ended because of it, the light having already died; a lift's ending starts its fade
            // here.
            let membership: Membership = switch (visit.membership, candidates[number]) {
            case let (nil, closes?): .member(until: closes)
            case (nil, nil): .never
            case let (.member(until), nil):
                until.timeIntervalSince(now) < Pad.redrawsEvery ? .timedOut : .ended(at: now)
            case let (decided?, _): decided
            }
            visits[number]?.membership = membership

            if let departedAt = visit.departedAt {
                let since = now.timeIntervalSince(departedAt)
                dots.append(Pad.Moment.Dot(
                    position: visit.lastDrawn ?? visit.position,
                    presence: .lifted(since: since, after: departedAt.timeIntervalSince(visit.landedAt)),
                    tapAge: nil, membership: reported(membership, at: now)))
            } else {
                visits[number]?.lastDrawn = visit.position
                let since = now.timeIntervalSince(visit.landedAt)
                dots.append(Pad.Moment.Dot(
                    position: visit.position, presence: .landed(since: since),
                    tapAge: nil, membership: reported(membership, at: now)))
            }
        }

        // Only the newest acknowledgement marks dots. Members still: these were lit until their tap
        // resolved, and handed over grey the acknowledgement would blink dark for a frame.
        if let newest = acknowledgements.last {
            let age = now.timeIntervalSince(newest.startedAt)
            dots += newest.positions.map {
                // `after: .infinity` is fully arrived: the tap's own opacity speaks for these dots
                // while drawn.
                Pad.Moment.Dot(
                    position: $0, presence: .lifted(since: age, after: .infinity), tapAge: age,
                    membership: .member(closesIn: .infinity))
            }
        }

        let taps = acknowledgements.map {
            Pad.Moment.Tap(positions: $0.positions, age: now.timeIntervalSince($0.startedAt))
        }

        return Pad.Moment(dots: dots, taps: taps, proportions: proportions)
    }

    /// Instants become a countdown and an age, so the producer and the pad never share a clock.
    private func reported(_ membership: Membership, at now: Date) -> Pad.Moment.Dot.Membership {
        switch membership {
        case let .member(until): .member(closesIn: until.timeIntervalSince(now))
        case let .ended(at): .ended(since: now.timeIntervalSince(at))
        case .timedOut, .never: .out
        }
    }
}
