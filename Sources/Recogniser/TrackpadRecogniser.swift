import Foundation
import Frames

/// Reads deliberate taps out of one trackpad's frames: N contacts that land together, stay put, and
/// lift together. Nothing asks what a contact is; a palm is left out because it did not land with
/// the others. Reached only through `Recogniser`.
struct TrackpadRecogniser {
    private let thresholds: Thresholds
    private let size: Size

    /// One contact's life on the glass.
    private struct Tracked {
        let landedAt: TimeInterval
        /// Where it landed. Travel is measured from here only, so a contact that wanders back has
        /// still travelled.
        let origin: Point
        var travel: Millimetres
        var liftedAt: TimeInterval?
    }

    /// The contacts that landed together and are still candidates to be one tap.
    private struct Cohort {
        let openedAt: TimeInterval
        /// When the tap window runs out, fixed once so the wake asked for and the wake acted on
        /// agree.
        let closesAt: TimeInterval
        var members: [ContactNumber]
        /// Sealed once the land window closes: a later contact is not part of this tap.
        var sealed: Bool
    }

    /// A gesture still waiting to find out whether another tap joins it. Not a `Gesture` yet: this
    /// one can still change.
    private struct PendingGesture {
        let fingers: Int
        var taps: Int
        var deadline: TimeInterval

        var settled: Gesture { Gesture(fingers: fingers, taps: taps) }
    }

    private var contacts: [ContactNumber: Tracked] = [:]
    private var cohort: Cohort?
    private var pending: PendingGesture?

    init(trackpad size: Size, thresholds: Thresholds = Thresholds()) {
        self.size = size
        self.thresholds = thresholds
    }

    // MARK: - What the caller does

    /// Reads one frame, and returns what settled, who is still in flight, and when to come back.
    /// Whatever fell due before this frame is settled first, so the expired gesture is reported
    /// ahead of anything this frame turns out to be. Every call that can move the deadline or the
    /// candidates answers with them, so no caller holds a stale one.
    mutating func ingest(_ frame: Frame) -> (recognitions: [Recognition], candidates: [ContactNumber: TimeInterval], nextWake: TimeInterval?) {
        var out = settle(at: frame.time)

        for contact in frame.contacts {
            switch contact.phase {
            case .down: land(contact, at: frame.time)
            case .lifted: lift(contact, at: frame.time)
            }
        }

        out.append(contentsOf: resolveCohort(at: frame.time))
        sweep()
        return (out, candidates, nextWake)
    }

    /// Moves time on without a frame: nothing arrives from a trackpad nobody is touching, so a
    /// waiting gesture or a held cohort would sit unresolved. Waking early or twice is harmless.
    mutating func wake(at time: TimeInterval) -> (recognitions: [Recognition], candidates: [ContactNumber: TimeInterval], nextWake: TimeInterval?) {
        let settled = settle(at: time)
        return (settled, candidates, nextWake)
    }

    /// The one door for the passage of time, crossed first on both ways in. Settling before
    /// anything else is touched keeps each deadline exact under timer jitter.
    private mutating func settle(at time: TimeInterval) -> [Recognition] {
        var out = expire(at: time)
        out.append(contentsOf: abandonStaleCohort(at: time))
        return out
    }

    /// When this next needs waking; nil when nothing is pending. Computed from the two fields that
    /// hold the deadlines, so there is nothing for a mutation to leave standing. Read by
    /// `Recogniser` for the earliest across trackpads, after the mutation and on its own line.
    var nextWake: TimeInterval? {
        [pending?.deadline, cohort?.closesAt].compactMap { $0 }.min()
    }

    /// The contacts still candidates to be one tap, each with when its window closes: the open
    /// cohort's members, sealed or not, since sealing bars joiners but not judging. The close
    /// travels with them so the light can go out as the window shuts.
    var candidates: [ContactNumber: TimeInterval] {
        guard let open = cohort else { return [:] }
        return Dictionary(uniqueKeysWithValues: open.members.map { ($0, open.closesAt) })
    }

    // MARK: - The glass

    /// Takes a contact the stream reports as down. Most calls are about one already tracked and
    /// only extend how far it has strayed; a new one opens a cohort or joins the open one.
    private mutating func land(_ contact: Contact, at time: TimeInterval) {
        if var known = contacts[contact.number] {
            known.travel = max(
                known.travel,
                size.millimetres(from: known.origin, to: contact.position)
            )
            contacts[contact.number] = known
            return
        }

        if var open = cohort {
            if !open.sealed, time - open.openedAt <= thresholds.landWindow {
                open.members.append(contact.number)
            } else {
                // Too late to join, and it closes the cohort to anything later. The contact stays
                // on the glass as a non-member, which is how a resting palm is left out without
                // being identified.
                open.sealed = true
            }
            cohort = open
        } else {
            cohort = Cohort(
                openedAt: time,
                closesAt: time + thresholds.tapWindow,
                members: [contact.number],
                sealed: false
            )
        }

        contacts[contact.number] = Tracked(
            landedAt: time,
            origin: contact.position,
            travel: 0,
            liftedAt: nil
        )
    }

    private mutating func lift(_ contact: Contact, at time: TimeInterval) {
        // A lift may arrive for a contact never seen down, and repeats while the stream mentions
        // it. Only the first counts.
        guard var known = contacts[contact.number], known.liftedAt == nil else { return }
        known.liftedAt = time
        contacts[contact.number] = known
    }

    /// Forgets contacts that have left the glass and belong to no cohort. A number is never reused,
    /// so without this the map grows for the life of the process.
    private mutating func sweep() {
        contacts = contacts.filter { number, tracked in
            tracked.liftedAt == nil || cohort?.members.contains(number) == true
        }
    }

    // MARK: - Judging a cohort

    /// Judges a cohort once every one of its members has left the glass.
    private mutating func resolveCohort(at time: TimeInterval) -> [Recognition] {
        guard let open = cohort else { return [] }
        let members = open.members.compactMap { contacts[$0] }
        guard !members.isEmpty else { cohort = nil; return [] }
        guard members.allSatisfy({ $0.liftedAt != nil }) else { return [] }

        cohort = nil
        sweep()

        let lifts = members.compactMap(\.liftedAt)
        let metrics = CohortMetrics(
            fingers: members.count,
            maxTravel: members.map(\.travel).max() ?? 0,
            liftSpread: lifts.max()! - lifts.min()!,
            duration: lifts.max()! - members.map(\.landedAt).min()!,
            span: span(of: members)
        )

        // In this order deliberately: a swipe whose fingers also straggled is a swipe.
        if metrics.maxTravel > thresholds.travelCap {
            return [Recognition(outcome: .tapRefused(.travelled, metrics), time: time)]
        }
        if metrics.liftSpread > thresholds.liftWindow {
            return [Recognition(outcome: .tapRefused(.staggeredLift, metrics), time: time)]
        }
        return [Recognition(outcome: .tapAccepted(metrics, members: open.members), time: time)]
            + count(metrics.fingers, at: time)
    }

    /// Gives up on a cohort still on the glass at the tap window: a hand settling, not a tap. A
    /// wake landing on `closesAt` must settle it. Its contacts stay down, so a tap reads past a
    /// resting palm.
    private mutating func abandonStaleCohort(at time: TimeInterval) -> [Recognition] {
        guard let open = cohort, time >= open.closesAt else { return [] }
        let members = open.members.compactMap { contacts[$0] }
        // A cohort that lives to settle always has a member still down: `resolveCohort` ends every
        // ingest. Returning with it left open would pin `nextWake` to an instant no wake can
        // settle.
        guard members.contains(where: { $0.liftedAt == nil }) else { return [] }

        cohort = nil
        sweep()

        // One finger settling is ordinary pointing, not a failed tap worth reporting.
        guard members.count >= 2, let firstLand = members.map(\.landedAt).min() else { return [] }
        return [Recognition(
            outcome: .tapRefused(
                .neverLifted,
                CohortMetrics(
                    fingers: members.count,
                    maxTravel: members.map(\.travel).max() ?? 0,
                    liftSpread: 0,
                    duration: time - firstLand,
                    span: span(of: members)
                )
            ),
            time: time
        )]
    }

    private func span(of members: [Tracked]) -> Millimetres {
        var widest: Millimetres = 0
        for (index, one) in members.enumerated() {
            for other in members[(index + 1)...] {
                widest = max(widest, size.millimetres(from: one.origin, to: other.origin))
            }
        }
        return widest
    }

    // MARK: - Counting taps into a gesture

    /// Adds a tap to the gesture being counted, and hands back the one it displaced. Nothing is
    /// emitted at the count reached: a gesture always waits out the interval, so a triple tap
    /// cannot fire the double-tap action on its way past, and every gesture is late by one
    /// interval.
    private mutating func count(_ fingers: Int, at time: TimeInterval) -> [Recognition] {
        var displaced: [Recognition] = []

        if var open = pending {
            if open.fingers == fingers {
                open.taps += 1
                open.deadline = time + thresholds.multiTapInterval
                pending = open
                return []
            }
            // A different finger count is a different gesture, so the one being counted can never
            // grow again. It goes now rather than waiting out a deadline whose answer is known.
            displaced.append(Recognition(outcome: .gesture(open.settled), time: time))
        }

        pending = PendingGesture(fingers: fingers, taps: 1, deadline: time + thresholds.multiTapInterval)
        return displaced
    }

    /// Emits the gesture being counted, once the interval has run out with nothing further.
    private mutating func expire(at time: TimeInterval) -> [Recognition] {
        guard let open = pending, time >= open.deadline else { return [] }
        pending = nil
        return [Recognition(outcome: .gesture(open.settled), time: time)]
    }
}
