import Foundation

/// Given what the stream reported and a time, says what happened. No clock, no run loop, no I/O.
/// One door in: settle whatever fell due at this time, then take whatever arrived. The one owner of
/// what is on the glass: a second would give one fact two lifetimes and deaths.
public struct Recogniser {
    /// One touch reported gone and down again inside this is one contact, not two. Also how long a
    /// lifted contact is kept for its touch to come back while its group is still down. A group
    /// that lifted whole is kept no time: a landing inside this interval is a new one.
    public static let dropoutInterval: TimeInterval = 0.080

    /// How near two contacts can be and still be two fingers: a touch reported farther than this
    /// from its hidden contact is another finger that was given its number. A moving contact may
    /// come back farther and be let go; travel refuses it anyway.
    public static let fingerSpacing: Millimetres = 5

    private var thresholds: Thresholds

    /// Every contact in play: still down, or lifted and not yet in a settled tap.
    private var contacts: [Contact] = []

    /// The latest time any read has carried. Time must not run backwards, or passed deadlines
    /// re-arm.
    private var latest: Instant?

    /// The gesture being counted, and the instant it fires. Never started while multiple taps are
    /// off.
    public private(set) var pending: PendingGesture?

    public init(thresholds: Thresholds) {
        self.thresholds = thresholds
    }

    // MARK: - The one door

    /// Takes what the stream reported at `time`, and answers with everything that settled. An empty
    /// read is time passing; reading early or twice is harmless.
    public mutating func read(_ samples: [Sample], at time: Instant) -> [Outcome] {
        let now = latest.map { max($0, time) } ?? time
        latest = now

        let owed = everythingOwed(by: now)
        for sample in samples { take(sample, at: now) }
        lift(whatIsMissingFrom: samples, at: now)
        noteWhatWasHidden(at: now)
        return owed + everythingOwed(by: now)
    }

    /// Settles every deadline due by `now`, in a loop: settling can create the next, already
    /// overdue.
    private mutating func everythingOwed(by now: Instant) -> [Outcome] {
        var outcomes: [Outcome] = []
        while let due = nextRead, due <= now { outcomes += settle(at: due) }
        return outcomes
    }

    /// Applies to groups already in flight: membership is recomputed from the buffer on every read.
    public mutating func set(thresholds: Thresholds) {
        self.thresholds = thresholds
    }

    // MARK: - The readings

    /// Every contact the engine has not concluded has left, each told when its group stops being
    /// able to tap. A hidden or dropped one counts: reporting it gone would make its dot leave and
    /// return. One that landed inside the palm guard carries no expiry at all. As of the last read,
    /// never live: a caller may hold a dropped contact one report too long.
    public var glass: [Contact] {
        guard let now = latest else { return [] }

        var expiry: [Int: Instant] = [:]
        for group in groups(of: Array(contacts.indices), joinedBy: landedTogether) {
            let expires = group.map { contacts[$0].landed }.min()! + thresholds.durationCap
            for index in group { expiry[index] = expires }
        }

        return contacts.indices.compactMap { index in
            guard isOnTheGlass(contacts[index], at: now) else { return nil }
            var contact = contacts[index]
            contact.expires = landedInTheGuard(contact) ? nil : expiry[index]
            return contact
        }
    }

    /// Whether the engine still believes this contact is there. The reading and the merge both ask
    /// it, so a contact cannot be off the glass yet still merge-able.
    private func isOnTheGlass(_ contact: Contact, at now: Instant) -> Bool {
        guard let lifted = contact.lifted else { return true }
        return contact.hidden || now - lifted < Self.dropoutInterval
    }

    /// When to come back: the earlier of the next group settling and the counted gesture firing.
    /// Nil when nothing is owed. A contact still down asks for nothing; its lift will.
    public var nextRead: Instant? {
        var due = settling.compactMap(settles)
        if let pending, !isHeldBack(pending) { due.append(pending.fires) }
        return due.min()
    }

    // MARK: - Reading the stream
    private mutating func take(_ sample: Sample, at now: Instant) {
        let index = contact(for: sample, at: now)
        contacts[index].position = sample.position
        contacts[index].travel = max(
            contacts[index].travel, contacts[index].origin.distance(to: sample.position)
        )
        if sample.phase == .lifted { contacts[index].lifted = now }
    }

    /// Where this sample's contact sits: still down for that touch, else dropped or hidden, else
    /// new. A touch number is reused across real lifts. A guarded contact that comes back keeps its
    /// origin, so a brush rolling inward never becomes a finger. The last eligible contact, not the
    /// first: one touch's contacts never overlap.
    private mutating func contact(for sample: Sample, at now: Instant) -> Int {
        if let down = contacts.firstIndex(where: { $0.isOf(sample) && $0.lifted == nil }) {
            return down
        }
        for index in contacts.indices
        where contacts[index].isOf(sample) && contacts[index].hidden
            && contacts[index].position.distance(to: sample.position) > Self.fingerSpacing {
            contacts[index].hidden = false
        }
        if let dropped = contacts.lastIndex(where: {
            $0.isOf(sample) && isOnTheGlass($0, at: now)
        }) {
            if !contacts[dropped].hidden && outlivedTheTapWindow(contacts[dropped])
                && !landedInTheGuard(contacts[dropped]) {
                // Measured as a new visit from here; the resting contact's own travel is never
                // published, since it can never be a tap.
                contacts[dropped].landedAgain = now
                contacts[dropped].origin = sample.position
                contacts[dropped].travel = 0
            } else {
                contacts[dropped].landedAgain = nil
            }
            contacts[dropped].lifted = nil
            contacts[dropped].hidden = false
            return dropped
        }
        contacts.append(Contact(landing: sample, at: now))
        return contacts.count - 1
    }

    /// Marks what this report hid: a contact gone that could never tap while a younger one is still
    /// down on its trackpad. Asked after the whole report is taken, so a same-report landing
    /// counts.
    private mutating func noteWhatWasHidden(at now: Instant) {
        for index in contacts.indices where contacts[index].lifted == now {
            let gone = contacts[index]
            contacts[index].hidden = canNeverTap(gone)
                && contacts.contains { isYounger($0, than: gone) }
        }
    }

    private func isYounger(_ contact: Contact, than other: Contact) -> Bool {
        contact.trackpad == other.trackpad && contact.lifted == nil && contact.landed > other.landed
    }

    /// Whether this contact can never be a tap: it joins no group, publishes nothing and holds
    /// nothing back.
    private func canNeverTap(_ contact: Contact) -> Bool {
        outlivedTheTapWindow(contact) || landedInTheGuard(contact)
    }

    private func outlivedTheTapWindow(_ contact: Contact) -> Bool {
        guard let lifted = contact.lifted else { return false }
        return lifted - contact.landed > thresholds.durationCap
    }

    /// Judged on where it landed, never where it is: a brush rolling inward stays guarded, and a
    /// finger sliding towards the edge stays a finger, refused for its travel like any other.
    private func landedInTheGuard(_ contact: Contact) -> Bool {
        thresholds.palmGuard?.covers(contact.origin, on: contact.size) ?? false
    }

    /// Lifts every contact the report left out, after `take`: a report lists every touch on the
    /// glass. Scoped to the trackpads it is about, so an empty read never lifts a hand the stream
    /// went quiet on: a dead stream must not read as a clean tap.
    private mutating func lift(whatIsMissingFrom samples: [Sample], at now: Instant) {
        let about = Set(samples.map(\.trackpad))

        for index in contacts.indices
        where contacts[index].lifted == nil
            && about.contains(contacts[index].trackpad)
            && !samples.contains(where: { contacts[index].isOf($0) }) {
            contacts[index].lifted = now
        }
    }

    // MARK: - Deciding

    /// A group whose every contact has left, and when the last of them did.
    private struct Settling {
        /// Indices into `contacts`.
        let held: [Int]
        let lastLift: Instant
        /// Whether a member can never tap. Such a group holds nothing back and is kept a dropout
        /// interval past its lift for its touch to reopen.
        let canNeverTap: Bool
        /// Whether the trackpad hid a member rather than the finger leaving.
        let hidden: Bool
    }

    private var settling: [Settling] {
        let lifted = contacts.indices.filter { contacts[$0].lifted != nil }
        return groups(of: lifted, joinedBy: ofOneTap).map { held in
            Settling(
                held: held, lastLift: lastLift(of: held.map { contacts[$0] }),
                canNeverTap: held.contains { canNeverTap(contacts[$0]) },
                hidden: held.contains { contacts[$0].hidden }
            )
        }
    }

    /// When that group settles: its last lift, plus the dropout interval only while a member could
    /// still flicker back. One that can never tap is kept a dropout interval past its own lift,
    /// never another's. A hidden one waits while a younger contact is down on its trackpad. It
    /// settles no earlier than an outlived contact that returned with it and left with it.
    private func settles(_ group: Settling) -> Instant? {
        if group.canNeverTap {
            // Members sit in landing order, so the first is what "younger" is measured from.
            let first = contacts[group.held[0]]
            if group.hidden, contacts.contains(where: { isYounger($0, than: first) }) { return nil }
            return group.lastLift + Self.dropoutInterval
        }
        var due = mayFlickerBack(group) ? group.lastLift + Self.dropoutInterval : group.lastLift
        for other in settling
        where other.canNeverTap && other.held.contains(where: { returnedWith(contacts[$0], group) }) {
            due = max(due, settles(other) ?? other.lastLift + Self.dropoutInterval)
        }
        return due
    }

    /// Whether that outlived contact's touch came back as this group landed and left as it lifted:
    /// the shape of a member. Its touch staying gone a dropout interval decides, so the group waits
    /// for it.
    private func returnedWith(_ contact: Contact, _ group: Settling) -> Bool {
        guard let landedAgain = contact.landedAgain, let lifted = contact.lifted else { return false }
        return group.held.contains { abs(contacts[$0].landed - landedAgain) <= thresholds.togetherInterval }
            && abs(lifted - group.lastLift) <= thresholds.togetherInterval
    }

    /// Whether a member of that ended group could yet come back as a flicker rather than a new
    /// landing: a companion is still down, or it is a lone contact and anything is. One that lifted
    /// whole cannot flicker: a thumb lifts between a run's taps for less than a dropout interval,
    /// and read as a flicker it would make every later tap count one finger short.
    private func mayFlickerBack(_ group: Settling) -> Bool {
        let companionDown = contacts.contains { other in
            other.lifted == nil && group.held.contains { landedTogether(contacts[$0], other) }
        }
        return companionDown || group.held.count == 1 && contacts.contains { $0.lifted == nil }
    }

    /// Judges every group settled by `now`, in the order they finished. First, outlived contacts
    /// whose touch never came back: one that landed and left with a tap was a finger of that hand,
    /// and is read back as a landing.
    private mutating func settle(at now: Instant) -> [Outcome] {
        let held = settling
        for group in held where group.canNeverTap {
            guard let due = settles(group), due <= now else { continue }
            for index in group.held {
                guard let landedAgain = contacts[index].landedAgain,
                    held.contains(where: { !$0.canNeverTap && returnedWith(contacts[index], $0) })
                else { continue }
                contacts[index].landed = landedAgain
                contacts[index].landedAgain = nil
            }
        }
        let ready = settling.filter { settles($0).map { $0 <= now } ?? false }
            .sorted { $0.lastLift < $1.lastLift }
        let groups = ready.map { $0.held.map { contacts[$0] } }
        let settled = Set(ready.flatMap(\.held))
        contacts = contacts.indices.filter { !settled.contains($0) }.map { contacts[$0] }

        var outcomes = groups.flatMap { judge($0) }
        if let pending, now >= pending.fires, !isHeldBack(pending) {
            outcomes += fire(at: pending.fires)
        }
        return outcomes
    }

    /// What a settled group turns out to be. Whether it could ever tap is asked first; one that
    /// could not publishes nothing, since anything drawing a contact has already shown that. Travel
    /// is then the one refusal published, and only where it is the whole reason it failed. The
    /// multiple-taps switch is read in `count` alone.
    private mutating func judge(_ members: [Contact]) -> [Outcome] {
        let tap = Tap(contacts: members)
        guard !members.contains(where: landedInTheGuard), tap.duration <= thresholds.durationCap
        else { return [] }
        guard tap.travel <= thresholds.travelCap else {
            return [.travelled(tap.travel, at: tap.lifted)]
        }
        return count(tap)
    }

    /// Answers an accepted tap: the count it displaced first, because it ended first, then the tap.
    /// With multiple taps on it joins the count or starts one, counted from its own lift; taps join
    /// only if finger count and trackpad match. With them off it is a gesture of one tap at once,
    /// and a count under way is displaced even by a tap that would have joined it.
    private mutating func count(_ tap: Tap) -> [Outcome] {
        let accepted = Outcome.tap(tap, at: tap.lifted)
        let single = Gesture(fingers: tap.fingers, taps: 1)

        guard thresholds.isMultiTapOn else {
            return fire(at: tap.lifted) + [accepted, .gesture(single, at: tap.lifted)]
        }

        let fires = tap.lifted + thresholds.multiTapInterval
        if let counted = pending, counted.joins(tap) {
            pending = PendingGesture(
                gesture: Gesture(fingers: tap.fingers, taps: counted.gesture.taps + 1),
                trackpad: tap.trackpad, fires: fires
            )
            return [accepted]
        }

        let displaced = fire(at: tap.lifted)
        pending = PendingGesture(gesture: single, trackpad: tap.trackpad, fires: fires)
        return displaced + [accepted]
    }

    /// A group still settling whose last lift is at or before the deadline could still be the
    /// joining tap, so the count waits. Anything still down cannot be, and nor can one that can
    /// never tap.
    private func isHeldBack(_ pending: PendingGesture) -> Bool {
        settling.contains { !$0.canNeverTap && $0.lastLift <= pending.fires }
    }

    /// Fires what is being counted, stamped at the instant that settled it.
    private mutating func fire(at instant: Instant) -> [Outcome] {
        guard let firing = pending else { return [] }
        pending = nil
        return [.gesture(firing.gesture, at: instant)]
    }

    // MARK: - The rule

    /// Two contacts are of one tap when they landed within the together interval of each other and
    /// lifted within it. Every pair must be close at both ends: chaining by landing is transitive,
    /// so its landings could span far more than the interval.
    private func ofOneTap(_ a: Contact, _ b: Contact) -> Bool {
        guard let left = a.lifted, let right = b.lifted else { return false }
        return landedTogether(a, b) && abs(left - right) <= thresholds.togetherInterval
    }

    /// The landing half alone, for contacts that have not lifted yet. One that landed inside the
    /// palm guard joins nothing: a brush arrives with the fingers and would otherwise be counted.
    private func landedTogether(_ a: Contact, _ b: Contact) -> Bool {
        a.trackpad == b.trackpad && abs(a.landed - b.landed) <= thresholds.togetherInterval
            && !landedInTheGuard(a) && !landedInTheGuard(b)
    }

    /// Returned in the order each group's first member appears, members in the order opened.
    private func groups(
        of indices: [Int], joinedBy related: (Contact, Contact) -> Bool
    ) -> [[Int]] {
        var groups: [[Int]] = []
        for index in indices {
            var merged = [index]
            var unrelated: [[Int]] = []
            for group in groups {
                if group.contains(where: { related(contacts[$0], contacts[index]) }) {
                    merged += group
                } else {
                    unrelated.append(group)
                }
            }
            groups = unrelated + [merged.sorted()]
        }
        return groups.sorted { $0[0] < $1[0] }
    }

    private func lastLift(of members: [Contact]) -> Instant {
        members.compactMap(\.lifted).max()!
    }
}
