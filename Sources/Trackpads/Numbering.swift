import Foundation
import Recognition

/// Hands out numbers standing in for the stream's opaque identity objects, keyed with `isEqual:`,
/// never on the object: the stream may hand out a fresh one for the same contact. A number is never
/// handed out twice, so what a reader holds after one is dropped is dead. This one forgets on
/// command only; `Permanent` and `Expiring` are the other policies.
public struct Numbering {
    private var assigned: [Key: Int] = [:]
    private var next = 1

    public init() {}

    public mutating func number(for object: NSObject) -> Int {
        let key = Key(object)
        if let known = assigned[key] { return known }
        let fresh = next
        next += 1
        assigned[key] = fresh
        return fresh
    }

    public mutating func forgetAll() {
        assigned.removeAll()
    }

    fileprivate mutating func forget(_ key: Key) {
        assigned.removeValue(forKey: key)
    }
}

public extension Numbering {
    /// A numbering with no way to drop a number. The absence is the whole type: a number handed out
    /// again would tell a reader of a recording that two visits to the glass were one.
    struct Permanent {
        private var numbering = Numbering()

        public init() {}

        public mutating func number(for object: NSObject) -> Int {
            numbering.number(for: object)
        }
    }

    /// A numbering whose numbers also go stale on their own, for things that announce no departure.
    /// The stream hands an identity object out again once finished with it, so when a number is old
    /// enough to be somebody else's is the caller's to say.
    struct Expiring {
        private var numbering = Numbering()
        private var seen: [Key: Instant] = [:]

        public init() {}

        public mutating func number(for object: NSObject, at time: Instant) -> Int {
            seen[Key(object)] = time
            return numbering.number(for: object)
        }

        public mutating func forgetAnythingNotSeen(since time: Instant) {
            for (key, last) in seen where last < time {
                numbering.forget(key)
                seen.removeValue(forKey: key)
            }
        }

        public mutating func forgetAll() {
            numbering.forgetAll()
            seen.removeAll()
        }
    }
}

/// One identity object as a dictionary key, written once: keying on `isEqual:` rather than the
/// object is the subtlety, and a second copy is where the two would drift.
private struct Key: Hashable {
    let object: NSObject
    init(_ object: NSObject) { self.object = object }
    static func == (a: Key, b: Key) -> Bool { a.object.isEqual(b.object) }
    func hash(into hasher: inout Hasher) { hasher.combine(object.hash) }
}
