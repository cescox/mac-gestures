import Foundation

/// What is on the trackpads as the engine believes it: every contact it holds, the rules for
/// keeping them in step with the stream, and when each stroke is final. It decides the swipe, as
/// the one decision made with fingers down; what a settled stroke means is the recogniser's.
struct Glass {
    /// One touch reported gone and down again inside this is one contact, not two: a fact about the
    /// hardware, not settable. Also how long a lifted contact is kept for its touch to come back,
    /// while its stroke may still be dropping out and for a resting finger the trackpad has stopped
    /// reporting, whose clock does not run while hidden.
    static let dropoutInterval: TimeInterval = 0.080

    /// How far a hidden contact's touch may be reported from where it was hidden and still be that
    /// contact coming back. Nearer than two fingers ever are, so a touch farther than this is
    /// another finger given its number. Set past the returns of a resting thumb: lower, and its
    /// returns land as new fingers and are refused for their travel.
    static let fingerSpacing: Millimetres = 8

    /// The values every decision is made by, held here so there is one copy.
    var thresholds: Thresholds

    /// Every contact in play: still down, or lifted and not yet in a settled stroke. One list,
    /// since `lifted` already tells them apart.
    private var contacts: [Contact] = []

    /// A trackpad that left: when, and which trackpads have reported since.
    private var departure: (at: Instant, reported: Set<TrackpadNumber>)?

    init(thresholds: Thresholds) {
        self.thresholds = thresholds
    }

    // MARK: - Reading the stream

    /// Takes one report: each sample onto its contact, then the lifts the report states by leaving
    /// a touch out, then what the report hid. Answers with every stroke the report swiped, each
    /// once.
    mutating func take(_ samples: [Sample], at now: Instant) -> [Stroke] {
        departure?.reported.formUnion(samples.map(\.trackpad))
        for sample in samples { take(sample, at: now) }
        lift(whatIsMissingFrom: samples, at: now)
        noteWhatWasHidden(at: now)
        return noteWhatSwiped(at: now)
    }

    /// Takes one sample onto the contact it belongs to, opening one if the touch is new.
    private mutating func take(_ sample: Sample, at now: Instant) {
        guard let index = indexOfContact(for: sample, at: now) else { return }
        contacts[index].position = sample.position
        contacts[index].travel = max(
            contacts[index].travel, contacts[index].origin.distance(to: sample.position)
        )
        if sample.phase == .lifted { contacts[index].lifted = now }
    }

    /// Where this sample's contact sits: still down for that touch, else just dropped or hidden,
    /// else new; a lift opens nothing, or a resting finger's end would be a tap. A hidden contact
    /// comes back where it was. A guarded contact is never a landing. The last eligible contact,
    /// not the first: one touch's contacts never overlap.
    private mutating func indexOfContact(for sample: Sample, at now: Instant) -> Int? {
        if let down = contacts.firstIndex(where: { $0.isOf(sample) && $0.lifted == nil }) {
            return down
        }
        for index in contacts.indices
        where contacts[index].isOf(sample) && contacts[index].hidden
            && contacts[index].position.distance(to: sample.position) > Self.fingerSpacing {
            contacts[index].hidden = false
        }
        if let dropped = contacts.lastIndex(where: {
            $0.isOf(sample) && isStillThere($0, at: now)
        }) {
            // Never a guarded contact: its return is a dropout healed, not a landing.
            let outlived = !landedInTheGuard(contacts[dropped]) && canNeverTap(at: dropped)
            if outlived {
                // A landing would start here, so the visit is measured from here. A hidden contact
                // too: a thumb creeps over a long rest and, measured from where it first landed,
                // would pass the drift and swipe.
                contacts[dropped].origin = sample.position
                contacts[dropped].travel = 0
            }
            contacts[dropped].landedAgain = outlived && !contacts[dropped].hidden ? now : nil
            contacts[dropped].lifted = nil
            contacts[dropped].hidden = false
            return dropped
        }
        guard sample.phase == .down else { return nil }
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
    /// contact is still down on its trackpad. A contact that swiped with companions is never
    /// hidden: a resting thumb given back as its fingers lift would otherwise hide them.
    private mutating func noteWhatWasHidden(at now: Instant) {
        for index in contacts.indices where contacts[index].lifted == now {
            let gone = contacts[index]
            let swipedAsAHand = gone.swiped
                && contacts.contains { !$0.isSame(as: gone) && landedTogether($0, gone) }
            contacts[index].hidden = canNeverTap(at: index) && !swipedAsAHand
                && contacts.contains { isYounger($0, than: gone) }
        }
    }

    /// Marks and answers every stroke this report carried past the drift, once: the members
    /// remember it, so a finger lifting cannot regroup the rest. Grouped by landing alone, lifted
    /// members included. Landing time is not asked, so resting fingers that then move cross too; a
    /// palm-guard stroke crosses nothing. A stroke that clicked never swipes.
    private mutating func noteWhatSwiped(at now: Instant) -> [Stroke] {
        var swiped: [Stroke] = []
        for stroke in strokes(of: landingGroups)
        where (stroke.lifted == nil || stroke.lifted == now)
            && !stroke.landedInTheGuard
            && !stroke.contacts.contains(where: \.swiped)
            && !stroke.contacts.contains(where: \.clicked)
            && stroke.movedTogether(past: thresholds.drift) {
            mark(stroke, \.swiped)
            swiped.append(stroke)
        }
        return swiped
    }

    /// Whether the fingers of `hand` have gone past the drift together since that reading of it,
    /// each contact found again by identity. Measured from that reading, never from the landing:
    /// what a hand did before the press is not the press's. With no contact left on the glass the
    /// answer is no, so a caller keeps any earlier yes itself.
    func movedTogether(since hand: Stroke) -> Bool {
        let ways = hand.contacts.compactMap { then in
            contacts.first { $0.isSame(as: then) }.map { $0.position - then.position }
        }
        return !ways.isEmpty && Displacement(averaging: ways).distance > thresholds.drift
    }

    /// Sets `flag` on every contact of `stroke`, which no stroke those contacts settle in can then
    /// tap past. A stroke is a copy, so the mark is made on the contacts themselves, found by
    /// identity.
    mutating func mark(_ stroke: Stroke, _ flag: WritableKeyPath<Contact, Bool>) {
        for index in contacts.indices
        where stroke.contacts.contains(where: { $0.isSame(as: contacts[index]) }) {
            contacts[index][keyPath: flag] = true
        }
    }

    // MARK: - What is on the glass

    /// Every stroke on the glass as settling reads it: the ended ones, grouped by both ends, and
    /// the ones still down, grouped by their landings alone. A contact still down joins no lifted
    /// one, which lets a deadline stand while fingers are still on the glass. Strokes and members
    /// come back in the order they were opened.
    var strokes: [Stroke] {
        let ended = contacts.indices.filter { contacts[$0].lifted != nil }
        let down = contacts.indices.filter { contacts[$0].lifted == nil }
        let groups = groups(of: ended, joinedBy: ofOneStroke)
            + groups(of: down, joinedBy: landedTogether)
        return strokes(of: groups.sorted { $0[0] < $1[0] })
    }

    /// Every stroke the engine has not concluded has left, with its window: what the recogniser
    /// publishes as its `glass`. Wider than the contacts still down, since a hidden or dropped
    /// contact is held open for its touch to come back. Grouped by landing alone, so the window is
    /// the whole group's and losing one member does not restart the clock.
    func stillThere(at now: Instant) -> [Stroke] {
        strokes(of: landingGroups
            .map { $0.filter { isStillThere(contacts[$0], at: now) } }
            .filter { !$0.isEmpty })
    }

    /// The hand on the glass at `now`: the stroke that landed last among those with a finger still
    /// down. Not a resting thumb, which landed long before the fingers, nor a palm-guard contact,
    /// which joins no stroke and would be taken for the hand.
    func hand(at now: Instant) -> Stroke? {
        stillThere(at: now)
            .filter { $0.lifted == nil && !$0.landedInTheGuard }
            .max { $0.landed < $1.landed }
    }

    /// Every contact grouped by its landing alone, whatever has lifted, as indices. Every window is
    /// read from this grouping.
    private var landingGroups: [[Int]] {
        groups(of: Array(contacts.indices), joinedBy: landedTogether)
    }

    /// The strokes those index groups make, each with the window its members share. Every grouping
    /// reads its window off the landing grouping: one member's landing group is every member's, so
    /// the first is asked.
    private func strokes(of groups: [[Int]]) -> [Stroke] {
        let landingGroups = landingGroups
        return groups.map { group in
            // Every contact is in exactly one landing group, so the search always finds it.
            let landingGroup = landingGroups.first { $0.contains(group[0]) }!
            return Stroke(
                contacts: group.map { contacts[$0] },
                tapWindowCloses: tapWindowCloses(of: landingGroup)
            )
        }
    }

    /// When the tap window of the contacts that landed together closes: their first landing plus
    /// the window, one instant for the group. Nil for a guarded contact, which never had one.
    private func tapWindowCloses(of landingGroup: [Int]) -> Instant? {
        guard !landedInTheGuard(contacts[landingGroup[0]]) else { return nil }
        return landingGroup.map { contacts[$0].landed }.min()! + thresholds.tapWindow
    }

    /// Whether the engine still believes this contact is there: down, hidden, or dropped so
    /// recently that its touch coming back would reopen this contact. `stillThere(at:)` and the
    /// merge in `indexOfContact(for:at:)` both ask this, so they cannot disagree.
    private func isStillThere(_ contact: Contact, at now: Instant) -> Bool {
        guard let lifted = contact.lifted else { return true }
        return contact.hidden || now - lifted < Self.dropoutInterval
    }

    // MARK: - When a stroke is final

    /// The earliest of the two kinds of deadline this glass names: a stroke becoming final, and the
    /// sweep that forgets what a departed trackpad was holding. Nil while neither is owed.
    var nextDeadline: Instant? {
        let sweep = departure.map { $0.at + Self.dropoutInterval }
        return (strokes.compactMap(settles) + [sweep].compactMap { $0 }).min()
    }

    /// Told that a trackpad left at `now`, without being told which. The one that left is the one
    /// that stays silent: macOS reports the fingers on every trackpad still here straight away.
    /// What it held is forgotten without being judged, since it can never be lifted and read as
    /// lifted, a finger that landed a moment before would be a tap.
    mutating func trackpadLeft(at now: Instant) {
        departure = (now, [])
    }

    /// Takes every stroke that is final by `now` off the glass, in the order they lifted. First the
    /// sweep of a departed trackpad's contacts, unjudged; then returns that stayed gone are read
    /// back as the visit they last made.
    mutating func settle(by now: Instant) -> [Stroke] {
        if let departure, departure.at + Self.dropoutInterval <= now {
            contacts.removeAll { !departure.reported.contains($0.trackpad) }
            self.departure = nil
        }
        let before = strokes
        for stroke in before where stroke.canNeverTap && hasSettled(stroke, by: now) {
            for contact in stroke.contacts
            where contact.landedAgain != nil
                && before.contains(where: { !$0.canNeverTap && returned(contact, with: $0) }) {
                moveLandingToReturn(contact)
            }
        }
        let ready = strokes.filter { hasSettled($0, by: now) }
            .sorted { $0.lifted! < $1.lifted! }
        remove(ready)
        return ready
    }

    /// Whether that stroke has settled by `now`. Never for one still down.
    private func hasSettled(_ stroke: Stroke, by now: Instant) -> Bool {
        settles(stroke).map { $0 <= now } ?? false
    }

    /// When that stroke settles: its last lift, plus the dropout interval only while a member could
    /// still come back; nil while it is still down. A stroke that can never be a tap waits only for
    /// its own touch, counted from its own lift; one holding a returned contact waits for its hold.
    private func settles(_ stroke: Stroke) -> Instant? {
        guard let lastLift = stroke.lifted else { return nil }
        if stroke.canNeverTap {
            // Members sit in the order opened, so the first is what "younger" is measured from.
            let first = stroke.contacts[0]
            let youngerDown = contacts.contains { isYounger($0, than: first) }
            if stroke.contacts.contains(where: \.hidden), youngerDown { return nil }
            return lastLift + Self.dropoutInterval
        }
        var due = mayComeBack(stroke) ? lastLift + Self.dropoutInterval : lastLift
        for other in strokes
        where other.canNeverTap && other.contacts.contains(where: { returned($0, with: stroke) }) {
            // `returned(_:with:)` needs the contact's lift, so `other` has ended. Its hold runs out
            // a dropout interval after that lift, hidden or not.
            due = max(due, other.lifted! + Self.dropoutInterval)
        }
        return due
    }

    /// Whether that outlived contact's touch came back as this stroke landed and left as it lifted:
    /// the shape of a member. Its touch staying gone a dropout interval decides, so the stroke
    /// waits for it.
    private func returned(_ contact: Contact, with stroke: Stroke) -> Bool {
        guard let landedAgain = contact.landedAgain, let lifted = contact.lifted,
            let lastLift = stroke.lifted
        else { return false }
        return stroke.contacts.contains { together($0.landed, landedAgain) } && together(lifted, lastLift)
    }

    /// Whether a member of that ended stroke could yet be reported back as a dropout: a companion
    /// is still down, or it is a lone contact and anything is. A stroke lifted whole cannot, or a
    /// thumb lifting between taps would make every later tap count one finger short.
    private func mayComeBack(_ stroke: Stroke) -> Bool {
        let companionDown = contacts.contains { other in
            other.lifted == nil && stroke.contacts.contains { landedTogether($0, other) }
        }
        return companionDown || stroke.fingers == 1 && contacts.contains { $0.lifted == nil }
    }

    /// Reads that contact back as the visit it last made: it landed when its touch came back. Asked
    /// of an outlived contact whose hold ran out without its touch returning.
    private mutating func moveLandingToReturn(_ contact: Contact) {
        guard let index = contacts.firstIndex(where: { $0.isSame(as: contact) }),
            let landedAgain = contacts[index].landedAgain
        else { return }
        contacts[index].landed = landedAgain
        contacts[index].landedAgain = nil
    }

    /// Takes settled strokes off the glass, matching contacts by identity rather than list
    /// position: a stroke is a value that has left the engine and carries no place in the list.
    private mutating func remove(_ strokes: [Stroke]) {
        let settled = strokes.flatMap(\.contacts)
        contacts.removeAll { contact in settled.contains { $0.isSame(as: contact) } }
    }

    // MARK: - Rules about a contact

    /// Whether `contact` is down on the same trackpad and landed after `other`: what hides a
    /// contact, and what keeps it hidden.
    private func isYounger(_ contact: Contact, than other: Contact) -> Bool {
        contact.trackpad == other.trackpad && contact.lifted == nil && contact.landed > other.landed
    }

    /// Whether this contact can never be a tap, whatever else happens, which lets a resting touch
    /// be hidden rather than let go. Asked of a stroke of one: the window is the group's, so a late
    /// contact is judged from the first landing.
    private func canNeverTap(at index: Int) -> Bool {
        strokes(of: [[index]])[0].canNeverTap
    }

    /// Judged on where it landed, never where it is: a brush rolling inward stays guarded, and a
    /// finger sliding towards the edge stays a finger, refused for its travel like any other.
    private func landedInTheGuard(_ contact: Contact) -> Bool {
        thresholds.palmGuard?.covers(contact.origin, on: contact.size) ?? false
    }

    // MARK: - Which contacts are one stroke

    /// Two contacts are of one stroke when they landed within the together interval of each other
    /// and lifted within it of each other; a stroke is a maximal group joined by that, on one
    /// trackpad. Each link must be close at both ends, but links chain: a stagger of contacts, each
    /// within the interval of the next, is one stroke even where the ends are further apart.
    private func ofOneStroke(_ a: Contact, _ b: Contact) -> Bool {
        guard let left = a.lifted, let right = b.lifted else { return false }
        return landedTogether(a, b) && together(left, right)
    }

    /// The landing half alone, for contacts that have not lifted. A contact that landed inside the
    /// palm guard is of no stroke: a brush arrives with the fingers and would be counted as one.
    private func landedTogether(_ a: Contact, _ b: Contact) -> Bool {
        a.trackpad == b.trackpad && together(a.landed, b.landed)
            && !landedInTheGuard(a) && !landedInTheGuard(b)
    }

    /// Whether two instants fall within the together interval of each other, either way round.
    private func together(_ a: Instant, _ b: Instant) -> Bool {
        abs(a - b) <= thresholds.togetherInterval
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
