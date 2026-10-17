import Foundation

/// The trackpad's button held down, and every rule about the fingers on it. It counts the hand as
/// the button went down but holds every finger landing while one of those is down; none can tap.
struct HeldPress {
    /// How long Tap to Click holds the button, which a hand holds far longer: a press released
    /// within this was a tap's. A starting point.
    static let tapToClickHold: TimeInterval = 0.010

    private let at: Instant
    /// Grows with fingers landing in its frame: macOS can hand the button over before that frame's
    /// report. Heard with no hand it stays at none, Tap to Click's drag or not.
    private var fingers: Int
    /// So a press undone as Tap to Click's gives back only what it took.
    private var newlyPressed: Set<Contact.ID>
    /// Only these are left out of reports by turns; a finger landing later lifts as any does.
    private var onTheButton: Set<Contact.ID>
    private var heardWith: Set<Contact.ID>
    private var inItsFrame: Set<Contact.ID> = []
    /// Kept once set: the fingers usually settle before the button comes up.
    private var slid = false

    /// With no hand it is still a press: its fingers join as their report arrives.
    init(at now: Instant, hand: [Contact], in contacts: inout [Contact]) {
        at = now
        fingers = hand.count
        newlyPressed = Set(hand.filter { !$0.wasPressed }.map(\.id))
        onTheButton = Set(hand.map(\.id))
        heardWith = onTheButton
        for index in contacts.indices where onTheButton.contains(contacts[index].id) {
            contacts[index].wasPressed = true
            contacts[index].slideOrigin = contacts[index].position
        }
    }

    func holds(_ contact: Contact) -> Bool {
        onTheButton.contains(contact.id) || newlyPressed.contains(contact.id)
    }

    /// Tap to Click's is told only at the release.
    func wouldClick(among contacts: [Contact], tapWindow: TimeInterval) -> Bool {
        counted(resting: resting(in: contacts, tapWindow: tapWindow)) > 0 && !slid
    }

    /// None for a press heard with nothing but resting fingers, which is macOS's.
    private func counted(resting: Set<Contact.ID>) -> Int {
        !heardWith.isEmpty && resting == heardWith ? 0 : fingers - resting.count
    }

    // MARK: - While it is held

    /// A press finger ended in this very report is still down: the trackpad ends a resting touch
    /// in the report a finger lands in beside it.
    func isJoined(byALandingAt now: Instant, among contacts: [Contact]) -> Bool {
        guard !onTheButton.isEmpty || !newlyPressed.isEmpty else { return wentDownNear(now) }
        return contacts.contains { holds($0) && ($0.ended == nil || $0.ended == now) }
    }

    mutating func join(_ contact: inout Contact, at now: Instant) {
        contact.wasPressed = true
        newlyPressed.insert(contact.id)
        if wentDownNear(now) { onTheButton.insert(contact.id) }
        guard now - at <= Glass.frame else { return }
        inItsFrame.insert(contact.id)
        if fingers > 0 { fingers += 1 }
    }

    /// macOS hands the button over ahead of a report stamped before it.
    private func wentDownNear(_ now: Instant) -> Bool {
        now - at <= Glass.dropoutInterval
    }

    /// Taken before a report, to carry the fingers it leaves out.
    func reported(in contacts: [Contact]) -> [Contact] {
        contacts.filter { onTheButton.contains($0.id) && $0.isReported }
    }

    /// Call after the glass lifts every touch missing from the report, before it notes the hidden.
    mutating func follow(
        _ samples: [Sample], from reported: [Contact], in contacts: inout [Contact],
        at now: Instant, drift: Millimetres
    ) {
        keepLeftOut(in: &contacts, at: now)
        carryLeftOut(past: samples, from: reported, in: &contacts)
        let held = contacts.filter(holds)
        if !slid, !held.isEmpty, Contact.slide(of: held).distance > drift { slid = true }
    }

    private func keepLeftOut(in contacts: inout [Contact], at now: Instant) {
        let oneReported = contacts.contains { holds($0) && $0.isReported }
        for index in contacts.indices where onTheButton.contains(contacts[index].id) {
            if oneReported, contacts[index].state == .lifted(at: now) {
                contacts[index].state = .leftOut(since: now)
            } else if !oneReported, contacts[index].isLeftOut {
                contacts[index].state = .lifted(at: now)
            }
        }
    }

    /// A finger left out moves with the hand: left behind, it would halve the press's slide and
    /// come back somewhere it never was.
    private func carryLeftOut(
        past samples: [Sample], from reported: [Contact], in contacts: inout [Contact]
    ) {
        let about = Set(samples.map(\.trackpad))
        let steps = reported.filter { about.contains($0.trackpad) }.compactMap { before in
            contacts.first { $0.isSame(as: before) && $0.isReported }
                .map { $0.position - before.position }
        }
        guard !steps.isEmpty else { return }
        let step = Displacement(median: steps)
        for index in contacts.indices
        where contacts[index].isLeftOut && about.contains(contacts[index].trackpad)
            && !samples.contains(where: { contacts[index].isOf($0) }) {
            contacts[index].move(to: contacts[index].position + step)
        }
    }

    mutating func renumber(_ old: Contact.ID, to new: Contact.ID) {
        if newlyPressed.remove(old) != nil { newlyPressed.insert(new) }
        if onTheButton.remove(old) != nil { onTheButton.insert(new) }
        if heardWith.remove(old) != nil { heardWith.insert(new) }
        if inItsFrame.remove(old) != nil { inItsFrame.insert(new) }
    }

    // MARK: - Its end

    /// Nil for a press that would not click, or was Tap to Click's, which gives back what it took.
    func release(at now: Instant, in contacts: inout [Contact], tapWindow: TimeInterval) -> Glass.Change? {
        let resting = resting(in: contacts, tapWindow: tapWindow)
        let held = contacts.indices.filter { holds(contacts[$0]) && !resting.contains(contacts[$0].id) }
        end(in: &contacts, at: now, leaving: resting)
        let tapToClick = now - at <= Self.tapToClickHold
        for index in held {
            contacts[index].slideOrigin = contacts[index].position
            if tapToClick, newlyPressed.contains(contacts[index].id) {
                contacts[index].wasPressed = false
            }
        }
        let counted = counted(resting: resting)
        guard !tapToClick, counted > 0, !slid else { return nil }
        return .released(fingers: counted, held: held.map { contacts[$0] }, at: now)
    }

    /// A finger left out lifts where it was left out: nothing says it stayed.
    func end(in contacts: inout [Contact], tapWindow: TimeInterval) {
        end(in: &contacts, at: nil, leaving: resting(in: contacts, tapWindow: tapWindow))
    }

    private func end(in contacts: inout [Contact], at released: Instant?, leaving resting: Set<Contact.ID>) {
        for index in contacts.indices {
            if resting.contains(contacts[index].id) { contacts[index].wasPressed = false }
            guard case let .leftOut(since) = contacts[index].state else { continue }
            contacts[index].state = .lifted(at: released ?? since)
        }
    }

    /// Judged at the end: the hand was chosen before its frame was reported. A frame finger gone
    /// within a frame is a hidden finger shown for an instant.
    private func resting(in contacts: [Contact], tapWindow: TimeInterval) -> Set<Contact.ID> {
        let stayed = contacts.filter { inItsFrame.contains($0.id) && !$0.endedWithinAFrame }
        guard let first = stayed.map(\.landed).min() else { return [] }
        let heard = contacts.filter { heardWith.contains($0.id) }
        let before = Hand.arrival(of: heard, backFrom: first, tapWindow: tapWindow).before
        return Set(before.map(\.id).filter(newlyPressed.contains))
    }
}
