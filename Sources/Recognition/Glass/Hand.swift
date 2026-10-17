import Foundation

/// The fingers on one trackpad that are the hand, read back from the last to land: each within
/// the tap window of the next came with it; the first that did not, and all before, were resting.
/// A press keeps fingers down from an earlier press, since a hand clicking again lifts only some.
/// Never a guarded contact, or a palm landing after the fingers would be taken for the hand.
struct Hand {
    /// Includes a finger just reported gone: its landing still says when the hand arrived.
    let contacts: [Contact]

    /// Never a finger reported gone, or a click would fire with a finger the hand no longer has.
    var down: [Contact] {
        contacts.filter { $0.ended == nil }
    }

    /// For a move, keeping only the earlier fingers the press under way holds.
    static func all(among strokes: [Stroke], tapWindow: TimeInterval) -> [Hand] {
        let present = fingers(among: strokes)
        let trackpads = present.map(\.trackpad).reduce(into: [TrackpadNumber]()) { seen, trackpad in
            if !seen.contains(trackpad) { seen.append(trackpad) }
        }
        return trackpads.map {
            hand(on: $0, among: present, tapWindow: tapWindow, keeping: \.held)
        }
    }

    /// What a press made now would be made by. A press that arrives as the fingers land is judged
    /// by the hand before them.
    static func latest(among strokes: [Stroke], tapWindow: TimeInterval) -> Hand? {
        let present = fingers(among: strokes)
        guard let last = present.max(by: { $0.landed < $1.landed }) else { return nil }
        return hand(on: last.trackpad, among: present, tapWindow: tapWindow, keeping: \.wasPressed)
    }

    static func arrival(
        of fingers: [Contact], backFrom landing: Instant, tapWindow: TimeInterval
    ) -> (arrived: [Contact], before: [Contact]) {
        var next = landing
        var arrived: [Contact] = []
        var before: [Contact] = []
        for finger in fingers.sorted(by: { $0.landed > $1.landed }) {
            if before.isEmpty, finger.landed + tapWindow >= next {
                arrived.append(finger)
                next = finger.landed
            } else {
                before.append(finger)
            }
        }
        return (arrived, before)
    }

    /// The fingers of every stroke with a finger still down, outside the guard, and not hidden.
    private static func fingers(among strokes: [Stroke]) -> [Contact] {
        strokes.filter { $0.ended == nil && !$0.landedInTheGuard }
            .flatMap(\.contacts).filter { !$0.isHidden }
    }

    private static func hand(
        on trackpad: TrackpadNumber, among present: [Contact], tapWindow: TimeInterval,
        keeping kept: (Contact) -> Bool
    ) -> Hand {
        let onIt = present.filter { $0.trackpad == trackpad }
        let last = onIt.map(\.landed).max()!
        let before = arrival(of: onIt, backFrom: last, tapWindow: tapWindow).before
        return Hand(contacts: onIt.filter { finger in
            !before.contains { $0.isSame(as: finger) } || kept(finger)
        })
    }
}
