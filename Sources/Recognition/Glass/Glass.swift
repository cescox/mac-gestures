import Foundation

/// The contacts on the trackpads as the engine sees them, down or lifted and not yet settled,
/// and when each stroke is final. It decides what the fingers did; the recogniser decides what
/// that means. Every write to a contact happens here or in the `HeldPress` it keeps. A contact
/// whose lift is never reported never ends: a stream that falls silent leaves nothing to clear.
struct Glass {
    /// A touch reported gone and back within this is one contact, not two. A fact about the
    /// hardware, not a setting.
    static let dropoutInterval: TimeInterval = 0.080

    /// How far a hidden contact's touch may come back and still be that contact: nearer than two
    /// fingers ever are. Too small and a resting thumb's returns stray as new fingers; too large
    /// and another finger is taken for it.
    static let fingerSpacing: Millimetres = 8

    /// How long a contact hidden under other fingers is still taken to be there once they lift:
    /// the trackpad can report a resting finger and a thumb beside it by turns, with quiets
    /// between. Also how long a contact let go of after its tap window is kept to be given back
    /// where it ended, a value borrowed rather than measured.
    static let longestQuiet: TimeInterval = 1

    /// The most two stamps of one sensor frame fall apart: a touch that begins and ends inside
    /// it never landed.
    static let frame: TimeInterval = 0.001

    private(set) var thresholds: Thresholds {
        didSet { keptGrouping = nil }
    }

    /// Every contact in play: down, or lifted and not yet in a settled stroke.
    private var contacts: [Contact] = [] {
        didSet { keptGrouping = nil }
    }

    private var keptGrouping: Grouping?

    /// A trackpad that left: when, and which trackpads have reported since.
    private var departure: (at: Instant, reported: Set<TrackpadNumber>)?

    /// When the departed trackpad's contacts are forgotten.
    private var sweep: Instant? {
        departure.map { $0.at + Self.dropoutInterval }
    }

    private var heldPress: HeldPress?

    /// The next contact's id, never reused, a stop included.
    private var nextContactID: Contact.ID = 1

    private var numbering = Numbering()

    /// Contacts settled a moment ago, for a touch given back where it ended or a lift reported
    /// twice.
    private var recentlySettled = RecentlySettled()

    private var landings = Landings()

    private(set) var now: Instant?

    init(thresholds: Thresholds) {
        self.thresholds = thresholds
    }

    /// What the fingers did, in the order it happened.
    enum Change {
        /// Strokes and hands that went past the drift in that report. One change for both, so
        /// the reader can order what each means.
        case crossed(strokes: [Stroke], hands: [Stroke], at: Instant)
        /// The button came up on a press that clicks: heard with fingers down, held longer than
        /// Tap to Click holds one, and not slid.
        case released(fingers: Int, held: [Contact], at: Instant)
        /// A stroke became final and left the glass.
        case settled(Stroke)
    }

    // MARK: - What it is told

    mutating func read(_ event: TrackpadEvent, at now: Instant) -> [Change] {
        self.now = now
        var changes: [Change] = []
        switch event {
        case let .touches(touches): changes = take(touches, at: now)
        case .released: changes = release(at: now)
        case .pressed: press(at: now)
        case .disconnected: disconnected(at: now)
        case .gap: gap(at: now)
        case .stopped: stopped()
        }
        publish()
        return changes
    }

    /// Moves the glass on to `now`, and answers with every stroke final by then, in lift order.
    mutating func advance(to now: Instant) -> [Change] {
        self.now = now
        let settled = settle(by: now)
        publish()
        return settled.map(Change.settled)
    }

    /// Replaces the thresholds; strokes already in flight are judged by the new ones.
    mutating func set(_ thresholds: Thresholds) {
        self.thresholds = thresholds
        publish()
    }

    /// A lasting gesture's fingers as the glass keeps them. Read-only, so the glass alone
    /// decides when it lets a hand go.
    struct Following {
        /// The followed contacts, in the order asked; nil for one let go.
        let contacts: [Contact?]
        /// When the glass gives the hand up, and the lift to stamp the end at. Nil while it
        /// keeps the hand.
        let letGo: (at: Instant, lifted: Instant)?
    }

    /// When a finger last landed on that trackpad. A healed dropout, a return from hiding or a
    /// repeated lift lands nothing.
    func lastLanding(on trackpad: TrackpadNumber) -> Instant? {
        landings.last(on: trackpad)
    }

    func follow(_ ids: [Contact.ID]) -> Following {
        let kept = ids.map(contact)
        return Following(contacts: kept, letGo: whenLetGo(of: kept.compactMap { $0 }))
    }

    private func contact(_ id: Contact.ID) -> Contact? {
        contacts.first { $0.id == id }.map(stamped)
    }

    private func stamped(_ contact: Contact) -> Contact {
        var stamped = contact
        stamped.held = isHeld(contact)
        return stamped
    }

    /// Every stroke that leaves the glass goes through here.
    private func handedOut(_ stroke: Stroke) -> Stroke {
        Stroke(
            contacts: stroke.contacts.map(stamped), tapWindowCloses: stroke.tapWindowCloses,
            pressWouldClick: heldPress?.wouldClick(among: contacts, tapWindow: thresholds.tapWindow)
                ?? false)
    }

    private func isHeld(_ contact: Contact) -> Bool {
        heldPress?.holds(contact) ?? false
    }

    /// When the glass gives up a followed hand, given the contacts of it still kept. A first
    /// finger lifting with others down is let go a dropout interval later, so a finger dropped
    /// for a moment does not end the move.
    private func whenLetGo(of present: [Contact]) -> (at: Instant, lifted: Instant)? {
        guard !present.isEmpty else { return now.map { ($0, $0) } }
        if let departure, let sweep,
            present.contains(where: { !departure.reported.contains($0.trackpad) }) {
            return (sweep, departure.at)
        }
        let lifts = present.compactMap { contact -> Instant? in
            guard case let .lifted(at) = contact.state else { return nil }
            return at
        }
        // A hand that left in a gap sends no next report: let go here, or its move never ends.
        if let gap = present.compactMap(\.gap).min() {
            return (gap, min(lifts.min() ?? gap, gap))
        }
        guard let first = lifts.min() else { return nil }
        if lifts.count == present.count, present.count > 1, !grouping.mayComeBack(present) {
            return (lifts.max()!, first)
        }
        return (first + Self.dropoutInterval, first)
    }

    // MARK: - What it publishes, worked out once per call

    /// Every stroke with a contact present, holding only those contacts. Its tap window stays
    /// the whole landing group's: a member leaving does not restart it.
    private(set) var strokes: [Stroke] = []

    private(set) var settling: [Stroke] = []

    /// The fingers a press made now would count.
    private(set) var fingersDown = 0

    /// The earliest deadline owed: a stroke becoming final, or the sweep.
    private(set) var deadline: Instant?

    private mutating func publish() {
        let grouping = grouped()
        strokes = now.map { present(at: $0, in: grouping) } ?? []
        fingersDown = Hand.latest(among: strokes, tapWindow: thresholds.tapWindow)?.down.count ?? 0
        settling = grouping.settling.map(handedOut)
        deadline = (settling.compactMap(grouping.settles) + [sweep].compactMap { $0 }).min()
    }

    // MARK: - Reading the stream

    private mutating func take(_ touches: [Touch], at now: Instant) -> [Change] {
        let reported = heldPress?.reported(in: contacts) ?? []
        recentlySettled.forget(by: now)
        let samples = numbering.samples(
            of: touches, keeping: Set(contacts.map(\.touch)).union(recentlySettled.touches))
        departure?.reported.formUnion(samples.map(\.trackpad))
        for sample in samples { take(sample, at: now) }
        forgetWhatCameBackAfterAGap(samples)
        lift(whatIsMissingFrom: samples, at: now)
        forgetTouchesReportedAgain(at: now)
        // Taken out while it writes: the contacts' `didSet` cannot run inside a write to the press.
        if var press = heldPress {
            press.follow(samples, from: reported, in: &contacts, at: now, drift: thresholds.drift)
            heldPress = press
        }
        // After the whole report, so a finger landing in it can be what hid a contact.
        noteWhatWasHidden(at: now)
        noteWhatWasUncovered(at: now, on: Set(samples.map(\.trackpad)))
        let strokes = noteWhatCrossed(at: now)
        let hands = noteWhatTheHandsCrossed(at: now)
        return strokes.isEmpty && hands.isEmpty ? [] : [.crossed(strokes: strokes, hands: hands, at: now)]
    }

    private mutating func take(_ sample: Sample, at now: Instant) {
        guard let index = indexOfContactDown(for: sample)
            ?? reopen(for: sample, at: now) ?? open(sample, at: now)
        else { return }
        contacts[index].move(to: sample.position)
        contacts[index].state = sample.phase == .lifted ? .lifted(at: now) : .down
    }

    private func indexOfContactDown(for sample: Sample) -> Int? {
        contacts.firstIndex { $0.isOf(sample) && $0.ended == nil }
    }

    /// Reopens the contact kept for that sample's touch, if any: the last match, the one the
    /// finger is coming back from. A guarded contact's return is a healed dropout, never a
    /// landing. An outlived one is measured from where it came back: a resting thumb creeps,
    /// and measured from its landing it would one day swipe.
    private mutating func reopen(for sample: Sample, at now: Instant) -> Int? {
        letGoOfHiddenContacts(thatAreNot: sample, at: now)
        guard let index = contacts.lastIndex(where: { $0.isOf(sample) && isKept($0, at: now) })
        else { return nil }
        // A held finger keeps where it landed: what it does now is the hand's, not a return.
        let outlived = !isHeld(contacts[index])
            && !thresholds.landedInTheGuard(contacts[index]) && grouped().outlived(contacts[index])
        contacts[index].landedAgain = outlived && !contacts[index].isHidden
            ? Contact.Return(at: now, elsewhere: !contacts[index].isGivenBack(by: sample)) : nil
        if outlived { contacts[index].measureAgain(from: sample.position, at: now) }
        contacts[index].state = .down
        return index
    }

    /// Opens a contact for that sample's touch. A lift opens nothing: a resting finger's first
    /// report can be its end, and opened it would be a tap. A touch given back exactly where it
    /// ended is the resting contact let go a moment ago, not a landing.
    private mutating func open(_ sample: Sample, at now: Instant) -> Int? {
        guard sample.phase == .down else { return nil }
        if var given = recentlySettled.takeBack(givenBackBy: sample) {
            given.state = .down
            given.landedAgain = nil
            contacts.append(given)
            return contacts.count - 1
        }
        var opened = Contact(nextContactID, landing: sample, at: now)
        opened.alreadyDown = !sample.began
        nextContactID += 1
        // macOS can report a press's fingers late or leave them out while it lasts, so a landing
        // while the press has a finger down, or none yet, joins it. One after its fingers have all
        // lifted is a hand of its own, and a brush the guard took joins no press.
        if heldPress?.isJoined(byALandingAt: now, among: contacts) == true,
            !thresholds.landedInTheGuard(opened) {
            heldPress?.join(&opened, at: now)
        }
        contacts.append(opened)
        if !opened.alreadyDown { landings.note(opened, at: now) }
        return contacts.count - 1
    }

    /// Forgets, unjudged, each contact carried across a gap that this report shows still where
    /// it was. Judged as lifting, a hand that stayed still through the gap would tap.
    private mutating func forgetWhatCameBackAfterAGap(_ samples: [Sample]) {
        contacts.removeAll { contact in
            contact.gap != nil && contact.isReported && samples.contains {
                $0.phase == .down && $0.trackpad == contact.trackpad
                    && $0.position.distance(to: contact.position) <= Self.fingerSpacing
            }
        }
    }

    /// Lifts every contact the report left out: the stream ends a touch by omission as often as
    /// by its phase. Only on the reported trackpads, so the silence of a dead stream never reads
    /// as a tap.
    private mutating func lift(whatIsMissingFrom samples: [Sample], at now: Instant) {
        let about = Set(samples.map(\.trackpad))

        for index in contacts.indices
        where contacts[index].isReported && about.contains(contacts[index].trackpad)
            && !samples.contains(where: { contacts[index].isOf($0) }) {
            contacts[index].state = .lifted(at: now)
        }
    }

    /// Forgets a contact ended within a frame of landing, under the touch of one just settled:
    /// the stream repeating that lift. Both conditions, never either: drumming fingers reuse the
    /// numbers they lifted with. Asked straight after the lifts, so nothing else here reads it.
    private mutating func forgetTouchesReportedAgain(at now: Instant) {
        let repeated = contacts.filter { contact in
            contact.state == .lifted(at: now) && contact.endedWithinAFrame
                && recentlySettled.repeatsALift(contact)
        }
        guard !repeated.isEmpty else { return }
        contacts.removeAll { contact in repeated.contains { $0.isSame(as: contact) } }
        for contact in repeated { landings.takeBack(madeBy: contact) }
    }

    /// Lets go of a hidden contact the sample cannot be: farther than the finger spacing, or
    /// in a later report than the one that uncovered it.
    private mutating func letGoOfHiddenContacts(thatAreNot sample: Sample, at now: Instant) {
        for index in contacts.indices
        where contacts[index].isOf(sample) && contacts[index].isHidden
            && (contacts[index].position.distance(to: sample.position) > Self.fingerSpacing
                || contacts[index].uncovered.map { now > $0.at } == true) {
            // The ended instant stands; what goes is the keeping.
            contacts[index].state = .lifted(at: contacts[index].ended!)
        }
    }

    /// Marks as hidden each outlived contact this report lifted while a younger one is down on
    /// its trackpad: the trackpad stops reporting a resting touch while other fingers are down.
    /// A contact that crossed with companions is a moving hand, never hidden.
    private mutating func noteWhatWasHidden(at now: Instant) {
        let grouping = grouped()
        for index in contacts.indices where contacts[index].state == .lifted(at: now) {
            let gone = contacts[index]
            let crossedAsAHand = gone.crossed != nil && !grouping.companions(of: gone).isEmpty
            guard grouping.outlived(gone), !crossedAsAHand, grouping.hasYoungerContactDown(than: gone)
            else { continue }
            let landing = contacts.contains {
                $0.trackpad == gone.trackpad && $0.landed == now && $0.ended == nil
            }
            contacts[index].state =
                .hidden(since: now, landing ? .byALanding(uncovered: nil) : .unexplained)
        }
    }

    /// Keeps a contact hidden by a landing through the quiet after its coverers lift, and lets
    /// it go at the next report on its trackpad unless a finger lands again where a coverer was.
    private mutating func noteWhatWasUncovered(at now: Instant, on trackpads: Set<TrackpadNumber>) {
        let grouping = grouped()
        for index in contacts.indices where trackpads.contains(contacts[index].trackpad) {
            let hidden = contacts[index]
            guard case let .hidden(since, .byALanding) = hidden.state else { continue }
            let younger = contacts.filter { $0.trackpad == hidden.trackpad && $0.landed > hidden.landed }
            if let uncovered = hidden.uncovered {
                // Two reports can carry one instant; only a later one says anything new.
                guard now > uncovered.at else { continue }
                let coveredAgain = younger.contains { finger in
                    finger.landed == now && uncovered.by.contains {
                        $0.distance(to: finger.position) <= Self.fingerSpacing
                    }
                }
                contacts[index].state = coveredAgain
                    ? .hidden(since: since, .byALanding(uncovered: nil)) : .lifted(at: since)
            } else if !grouping.hasYoungerContactDown(than: hidden) {
                let uncovered = Contact.Uncovered(at: now, by: younger.map(\.position))
                contacts[index].state = .hidden(since: since, .byALanding(uncovered: uncovered))
            }
        }
    }

    /// Marks and answers every stroke that went past the drift together, once. A member that
    /// lifted a moment ago still counts, so a fast swipe crossing in its last report is a
    /// swipe. A guarded stroke crosses nothing.
    private mutating func noteWhatCrossed(at now: Instant) -> [Stroke] {
        var crossed: [Stroke] = []
        for stroke in present(at: now, in: grouped())
        where (stroke.ended == nil || stroke.ended == now)
            && !stroke.landedInTheGuard
            && stroke.crossed == nil {
            // By the slide, not `Stroke.displacement`, so a pressed hand crosses when its press
            // slides.
            guard Contact.slide(of: stroke.contacts).displacement.distance > thresholds.drift else { continue }

            for index in contacts.indices
            where stroke.contacts.contains(where: contacts[index].isSame) {
                contacts[index].crossed = now
            }
            // Read back once marked, so the stroke answered says it crossed.
            crossed.append(handedOut(Stroke(
                contacts: stroke.contacts.compactMap { member in
                    contacts.first { $0.isSame(as: member) }
                },
                tapWindowCloses: stroke.tapWindowCloses)))
        }
        return crossed
    }

    private mutating func noteWhatTheHandsCrossed(at now: Instant) -> [Stroke] {
        let grouping = grouped()
        var crossed: [Stroke] = []
        for hand in Hand.all(among: present(at: now, in: grouping), tapWindow: thresholds.tapWindow)
        where !hand.contacts.contains(where: { $0.handCrossed != nil })
            && Contact.slide(of: hand.contacts).displacement.distance > thresholds.drift {
            for index in contacts.indices
            where hand.contacts.contains(where: contacts[index].isSame) {
                contacts[index].handCrossed = now
            }
            crossed.append(handedOut(Stroke(
                contacts: hand.contacts.compactMap { finger in
                    contacts.first { $0.isSame(as: finger) }
                },
                tapWindowCloses: grouping.tapWindowCloses(of: hand.contacts[0]))))
        }
        return crossed
    }

    // MARK: - The press

    /// The button went down: the latest hand presses, and any press under way ends unanswered.
    /// Whether it clicks is decided at the release, since only then is it known it did not slide.
    private mutating func press(at now: Instant) {
        endPress()
        let strokes = present(at: now, in: grouped())
        let hand = Hand.latest(among: strokes, tapWindow: thresholds.tapWindow)?.down ?? []
        heldPress = HeldPress(at: now, hand: hand, in: &contacts)
    }

    private mutating func release(at now: Instant) -> [Change] {
        guard let released = heldPress else { return [] }
        heldPress = nil
        return released.release(at: now, in: &contacts, tapWindow: thresholds.tapWindow).map { [$0] } ?? []
    }

    private mutating func endPress() {
        guard let press = heldPress else { return }
        heldPress = nil
        press.end(in: &contacts, tapWindow: thresholds.tapWindow)
    }

    // MARK: - What is on the glass

    /// The contacts grouped as they stand, kept until the next write. Never stale while a
    /// grouping is built from the contacts and thresholds alone, whose `didSet` drops it.
    private mutating func grouped() -> Grouping {
        let grouping = self.grouping
        keptGrouping = grouping
        return grouping
    }

    private var grouping: Grouping {
        keptGrouping ?? Grouping(of: contacts, by: thresholds)
    }

    private func present(at now: Instant, in grouping: Grouping) -> [Stroke] {
        grouping.landing.compactMap { stroke in
            let present = stroke.contacts.filter { isPresent($0, at: now) }
            guard !present.isEmpty else { return nil }
            return handedOut(Stroke(contacts: present, tapWindowCloses: stroke.tapWindowCloses))
        }
    }

    /// Whether a finger is believed there now. Narrower than what the glass keeps: a contact
    /// hidden unexplained is kept for its touch to return, but nothing counts it.
    private func isPresent(_ contact: Contact, at now: Instant) -> Bool {
        guard contact.gap == nil else { return false }
        switch contact.state {
        case .down, .leftOut, .hidden(_, .byALanding): return true
        case let .hidden(since, .unexplained), let .lifted(since):
            return now < since + Self.dropoutInterval
        }
    }

    private func isKept(_ contact: Contact, at now: Instant) -> Bool {
        guard case let .lifted(at) = contact.state else { return true }
        return now < at + Self.dropoutInterval
    }

    // MARK: - When a stroke is final

    /// Takes every stroke final by `now` off the glass, in lift order. An outlived contact that
    /// came back with a tap and left with it is first read back as a member of that tap.
    private mutating func settle(by now: Instant) -> [Stroke] {
        if let departure, let sweep, sweep <= now {
            // A press holding a finger of the trackpad that left goes unanswered, as at a gap.
            let leaving = { (contact: Contact) in !departure.reported.contains(contact.trackpad) }
            if contacts.contains(where: { isHeld($0) && leaving($0) }) {
                endPress()
            }
            contacts.removeAll(where: leaving)
            recentlySettled.forget(notOn: departure.reported)
            self.departure = nil
        }
        let before = grouped()
        for stroke in before.settling where stroke.outlived && before.hasSettled(stroke, by: now) {
            for contact in stroke.contacts
            where contact.landedAgain != nil && (before.cameBackAndTapped(contact)
                || before.settling.contains { !$0.outlived && before.returned(contact, with: $0) }) {
                moveLandingToReturn(contact)
            }
        }
        let after = grouped()
        let ready = after.settling.filter { after.hasSettled($0, by: now) }
            .sorted { $0.ended! < $1.ended! }
        remove(ready)
        recentlySettled.keep(ready)
        return ready.map(handedOut)
    }

    /// Reads that contact back as its last visit, under a new id: one id is one visit, so
    /// nothing that drew the first mistakes the second for it.
    private mutating func moveLandingToReturn(_ contact: Contact) {
        guard let index = contacts.firstIndex(where: { $0.isSame(as: contact) }),
            let landedAgain = contacts[index].landedAgain
        else { return }
        let visit = nextContactID
        nextContactID += 1
        heldPress?.renumber(contacts[index].id, to: visit)
        contacts[index].id = visit
        contacts[index].landed = landedAgain.at
        contacts[index].landedAgain = nil
        contacts[index].alreadyDown = false
    }

    private mutating func remove(_ strokes: [Stroke]) {
        let settled = strokes.flatMap(\.contacts)
        contacts.removeAll { contact in settled.contains { $0.isSame(as: contact) } }
    }

    // MARK: - Losing track

    /// A trackpad was disconnected, unnamed. macOS reports every remaining trackpad at once, so
    /// the one silent until the sweep left, and its contacts are forgotten unjudged: read as
    /// lifted, a finger just landed would tap.
    private mutating func disconnected(at now: Instant) {
        departure = (now, [])
    }

    /// A gap in the stream: lifts during it went unreported, so touch numbers are dropped and
    /// the press goes unanswered — a click nobody can vouch for is the worst false fire. The
    /// contacts stay, marked, for the next report to settle.
    private mutating func gap(at now: Instant) {
        numbering.forgetTouches()
        recentlySettled.forgetAll()
        for index in contacts.indices where contacts[index].gap == nil {
            contacts[index].gap = now
        }
        endPress()
    }

    /// Listening stopped: drops everything unjudged, since a resting hand judged now would read
    /// as a tap. The counters carry on, so no id is handed out twice.
    private mutating func stopped() {
        contacts.removeAll()
        recentlySettled.forgetAll()
        departure = nil
        heldPress = nil
        numbering.forgetAll()
        landings.forgetAll()
    }
}
