import Foundation

/// What is on the trackpads as the engine believes it: every contact it holds, and the rules for
/// keeping them in step with the stream. The one owner of what is on the glass. A contact whose
/// lift is never reported never ends, so a silent stream leaves nothing to clear.
public struct Glass {
    /// One touch reported gone and down again inside this is one contact, not two: a fact about the
    /// hardware, not settable. Also how long a lifted contact is kept for its touch to come back,
    /// except a stroke that lifted whole, whose members landing again are new landings.
    public static let dropoutInterval: TimeInterval = 0.080

    /// How near two contacts can be and still be two fingers: a touch reported farther than this
    /// from its hidden contact is another finger that was given its number. A moving contact may
    /// come back farther and be let go; travel refuses it anyway.
    public static let fingerSpacing: Millimetres = 5

    /// The values every decision is made by, held here so there is one copy.
    var thresholds: Thresholds

    /// Every contact in play: still down, or lifted and not yet in a settled stroke. One list,
    /// since `lifted` already tells them apart.
    private(set) var contacts: [Contact] = []

    init(thresholds: Thresholds) {
        self.thresholds = thresholds
    }

    // MARK: - Reading the stream

    /// Takes one report: each sample onto its contact, then the lifts the report states by leaving
    /// a touch out, then what the report hid.
    mutating func take(_ samples: [Sample], at now: Instant) {
        for sample in samples { take(sample, at: now) }
        lift(whatIsMissingFrom: samples, at: now)
        noteWhatWasHidden(at: now)
    }

    /// Takes one sample onto the contact it belongs to, opening one if the touch is new.
    private mutating func take(_ sample: Sample, at now: Instant) {
        let index = contact(for: sample, at: now)
        contacts[index].position = sample.position
        contacts[index].travel = max(
            contacts[index].travel, contacts[index].origin.distance(to: sample.position)
        )
        if sample.phase == .lifted { contacts[index].lifted = now }
    }

    /// Where this sample's contact sits: the one still down for that touch, else one just dropped
    /// or hidden, else a new one. A hidden contact comes back where it was; farther than a finger's
    /// spacing, its number went to another finger. A guarded contact is never a landing. The last
    /// eligible contact, not the first: one touch's contacts never overlap.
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

    /// Lifts every contact the report left out, after the samples are taken. A report lists every
    /// touch on the glass, so one missing has left. Scoped to the trackpads reported: an empty read
    /// must never lift a hand, or a dead stream would read as a clean tap.
    private mutating func lift(whatIsMissingFrom samples: [Sample], at now: Instant) {
        let about = Set(samples.map(\.trackpad))

        for index in contacts.indices
        where contacts[index].lifted == nil
            && about.contains(contacts[index].trackpad)
            && !samples.contains(where: { contacts[index].isOf($0) }) {
            contacts[index].lifted = now
        }
    }

    /// Marks what this report hid: a contact reported gone that could never tap, while a younger
    /// contact is still down on its trackpad. Asked once the whole report is taken, so a finger
    /// landing in the same report counts. Reports stamped with one instant are one instant, so the
    /// second re-asks with what it added.
    private mutating func noteWhatWasHidden(at now: Instant) {
        for index in contacts.indices where contacts[index].lifted == now {
            let gone = contacts[index]
            contacts[index].hidden = canNeverTap(gone)
                && contacts.contains { isYounger($0, than: gone) }
        }
    }

    // MARK: - What the recogniser settles

    /// Reads that contact back as the visit it last made: it landed when its touch came back. Asked
    /// of an outlived contact whose hold ran out without its touch returning.
    mutating func readBack(_ contact: Contact) {
        guard let index = contacts.firstIndex(where: { $0.isSame(as: contact) }),
            let landedAgain = contacts[index].landedAgain
        else { return }
        contacts[index].landed = landedAgain
        contacts[index].landedAgain = nil
    }

    /// Takes settled strokes off the glass, matching contacts by identity rather than list
    /// position: a stroke is a value that has left the engine and carries no place in the buffer.
    mutating func remove(_ strokes: [Stroke]) {
        let settled = strokes.flatMap(\.contacts)
        contacts.removeAll { contact in settled.contains { $0.isSame(as: contact) } }
    }

    // MARK: - Rules about a contact

    /// Every contact the engine has not concluded has left, each told when its stroke stops being
    /// able to tap. Wider than the contacts still down: a hidden or dropped contact is held for its
    /// touch, and reporting it gone would make a dot leave and return.
    func onTheGlass(at now: Instant) -> [Contact] {
        var expiry: [Int: Instant] = [:]
        for group in groups(of: Array(contacts.indices), joinedBy: landedTogether) {
            // A group is never empty: `groups` seeds each one with the index it starts from.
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

    func isYounger(_ contact: Contact, than other: Contact) -> Bool {
        contact.trackpad == other.trackpad && contact.lifted == nil && contact.landed > other.landed
    }

    /// Whether this contact can never be a tap, whatever else happens: it joins no stroke,
    /// publishes nothing and holds no count back. Every site that asks asks this, not either
    /// reason.
    func canNeverTap(_ contact: Contact) -> Bool {
        outlivedTheTapWindow(contact) || landedInTheGuard(contact)
    }

    func outlivedTheTapWindow(_ contact: Contact) -> Bool {
        guard let lifted = contact.lifted else { return false }
        return lifted - contact.landed > thresholds.durationCap
    }

    /// Judged on where it landed, never where it is: a brush rolling inward stays guarded, and a
    /// finger sliding towards the edge stays a finger, refused for its travel like any other.
    func landedInTheGuard(_ contact: Contact) -> Bool {
        thresholds.palmGuard?.covers(contact.origin, on: contact.size) ?? false
    }

    // MARK: - Which contacts are one stroke

    /// Every stroke on the glass: the ended ones, grouped by both ends, and the ones still down,
    /// grouped by their landings alone. A contact still down joins no lifted one, which lets a
    /// deadline stand while fingers are still on the glass. Strokes and members come back in the
    /// order they were opened.
    var strokes: [Stroke] {
        let ended = contacts.indices.filter { contacts[$0].lifted != nil }
        let down = contacts.indices.filter { contacts[$0].lifted == nil }
        return (groups(of: ended, joinedBy: ofOneStroke) + groups(of: down, joinedBy: landedTogether))
            .sorted { $0[0] < $1[0] }
            .map { Stroke(contacts: $0.map { contacts[$0] }) }
    }

    /// Two contacts are of one stroke when they landed within the together interval of each other
    /// and lifted within it of each other; a stroke is a maximal group joined by that, on one
    /// trackpad. Every pair must be close at both ends: chaining by landing alone is transitive, so
    /// its landings could span far more than the interval.
    private func ofOneStroke(_ a: Contact, _ b: Contact) -> Bool {
        guard let left = a.lifted, let right = b.lifted else { return false }
        return landedTogether(a, b) && abs(left - right) <= thresholds.togetherInterval
    }

    /// The landing half alone, for contacts that have not lifted. A contact that landed inside the
    /// palm guard is of no stroke: a brush arrives with the fingers and would be counted as one.
    func landedTogether(_ a: Contact, _ b: Contact) -> Bool {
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
}
