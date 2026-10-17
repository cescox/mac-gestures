import Foundation

/// How the glass's contacts group into strokes at one moment, and when each is final. Read-only,
/// and true only until the glass's next write.
struct Grouping {
    private let contacts: [Contact]
    private let thresholds: Thresholds

    /// What crossings are read from and published strokes made of.
    let landing: [Stroke]

    /// A contact down joins no lifted one, so fingers that left first are their own stroke.
    let settling: [Stroke]

    init(of contacts: [Contact], by thresholds: Thresholds) {
        self.contacts = contacts
        self.thresholds = thresholds
        let landing = Self.groups(
            of: Array(contacts.indices), in: contacts, joinedBy: thresholds.landedTogether)
        // A stroke's window is its landing group's, for any subset of it.
        var closes: [Int: Instant?] = [:]
        for group in landing {
            let window = Self.tapWindowCloses(of: group.map { contacts[$0] }, by: thresholds)
            for index in group { closes[index] = window }
        }
        func strokes(of groups: [[Int]]) -> [Stroke] {
            groups.map { group in
                Stroke(contacts: group.map { contacts[$0] }, tapWindowCloses: closes[group[0]]!)
            }
        }
        self.landing = strokes(of: landing)
        let ended = contacts.indices.filter { contacts[$0].ended != nil }
        let down = contacts.indices.filter { contacts[$0].ended == nil }
        settling = strokes(of: (
            Self.groups(of: ended, in: contacts, joinedBy: thresholds.ofOneStroke)
                + Self.groups(of: down, in: contacts, joinedBy: thresholds.landedTogether)
        ).sorted { $0[0] < $1[0] })
    }

    /// `Stroke.outlived`, asked of a stroke of one with its landing group's window.
    func outlived(_ contact: Contact) -> Bool {
        Stroke(contacts: [contact], tapWindowCloses: tapWindowCloses(of: contact)).outlived
    }

    func tapWindowCloses(of contact: Contact) -> Instant? {
        // Every contact is in exactly one landing group, so the search always finds it.
        landing.first { $0.contacts.contains { $0.isSame(as: contact) } }!.tapWindowCloses
    }

    func companions(of contact: Contact) -> [Contact] {
        contacts.filter { !$0.isSame(as: contact) && thresholds.landedTogether($0, contact) }
    }

    // MARK: - When a stroke is final

    func hasSettled(_ stroke: Stroke, by now: Instant) -> Bool {
        settles(stroke).map { $0 <= now } ?? false
    }

    /// At its last lift, plus a dropout interval if a member may come back or a press made it.
    /// An outlived stroke, a dropout interval after its own lift, never the younger contacts':
    /// a rolling tap's first finger hides like a thumb. Hidden under a younger contact, never;
    /// after, not before the quiet runs out, nor before one that came back with it is decided.
    func settles(_ stroke: Stroke) -> Instant? {
        guard let lastLift = stroke.ended else { return nil }
        if stroke.outlived {
            // Members sit in the order opened, so the first is what "younger" is measured from.
            if stroke.contacts.contains(where: \.isHidden) {
                if hasYoungerContactDown(than: stroke.contacts[0]) { return nil }
                if let uncovered = stroke.contacts.compactMap(\.uncovered?.at).max() {
                    return uncovered + Glass.longestQuiet
                }
            }
            return lastLift + Glass.dropoutInterval
        }
        let wait = mayComeBack(stroke.contacts) || stroke.wasPressed
        var due = wait ? lastLift + Glass.dropoutInterval : lastLift
        for other in settling
        where other.outlived && other.contacts.contains(where: { returned($0, with: stroke) }) {
            // `returned(_:with:)` needs the contact's lift, so `other` has ended.
            due = max(due, other.ended! + Glass.dropoutInterval)
        }
        return due
    }

    /// The shape of a member, from a contact whose landing says it is not one.
    func returned(_ contact: Contact, with stroke: Stroke) -> Bool {
        guard let landedAgain = contact.landedAgain?.at, let lifted = contact.ended,
            let lastLift = stroke.ended
        else { return false }
        return stroke.contacts.contains { thresholds.together($0.landed, landedAgain) }
            && thresholds.together(lifted, lastLift)
    }

    /// Two came back elsewhere and left as a tap. One alone is not enough: a resting thumb creeping
    /// through a dropout comes back elsewhere too.
    func cameBackAndTapped(_ contact: Contact) -> Bool {
        guard let landedAgain = contact.landedAgain?.at, let lifted = contact.ended,
            leftAsATap(contact)
        else { return false }
        return contacts.contains { other in
            guard !other.isSame(as: contact), other.trackpad == contact.trackpad,
                leftAsATap(other), let otherLandedAgain = other.landedAgain?.at,
                let otherLifted = other.ended
            else { return false }
            return thresholds.together(otherLandedAgain, landedAgain)
                && thresholds.together(otherLifted, lifted)
        }
    }

    private func leftAsATap(_ contact: Contact) -> Bool {
        guard let landedAgain = contact.landedAgain, landedAgain.elsewhere,
            let lifted = contact.ended
        else { return false }
        return lifted - landedAgain.at <= thresholds.tapWindow
    }

    /// A stroke that lifted whole cannot: else a thumb lifting between the taps of a run would
    /// leave every later tap a finger short.
    func mayComeBack(_ lifted: [Contact]) -> Bool {
        let companionDown = lifted.contains { companions(of: $0).contains { $0.ended == nil } }
        return companionDown || lifted.count == 1 && contacts.contains { $0.ended == nil }
    }

    /// What hides a contact, and what keeps it hidden.
    func hasYoungerContactDown(than contact: Contact) -> Bool {
        contacts.contains {
            $0.trackpad == contact.trackpad && $0.ended == nil && $0.landed > contact.landed
        }
    }

    // MARK: - Grouping

    /// Nil for a guarded group; already closed as first heard for a group already down.
    private static func tapWindowCloses(of group: [Contact], by thresholds: Thresholds) -> Instant? {
        guard !thresholds.landedInTheGuard(group[0]) else { return nil }
        let landed = group.map(\.landed).min()!
        return group[0].alreadyDown ? landed : landed + thresholds.tapWindow
    }

    private static func groups(
        of indices: [Int], in contacts: [Contact], joinedBy related: (Contact, Contact) -> Bool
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

extension Thresholds {
    /// Links chain, so a stagger is one stroke even where its ends are further apart.
    func ofOneStroke(_ a: Contact, _ b: Contact) -> Bool {
        guard let left = a.ended, let right = b.ended else { return false }
        return landedTogether(a, b) && together(left, right)
    }

    /// A guarded contact joins nothing: a brush arrives with the fingers and would count as one.
    /// A contact already down joins only others first heard with it.
    func landedTogether(_ a: Contact, _ b: Contact) -> Bool {
        a.trackpad == b.trackpad && together(a.landed, b.landed) && a.alreadyDown == b.alreadyDown
            && !landedInTheGuard(a) && !landedInTheGuard(b)
    }

    func together(_ a: Instant, _ b: Instant) -> Bool {
        abs(a - b) <= togetherInterval
    }
}
