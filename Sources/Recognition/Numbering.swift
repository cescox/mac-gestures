
/// Hands out numbers standing in for whatever the stream uses to tell one thing from another. A
/// number is never handed out twice, so a dropped number is dead rather than somebody else's. This
/// one forgets on command only; `Permanent` never does and `Expiring` lets numbers go stale.
public struct Numbering {
    private var assigned: [AnyHashable: Int] = [:]
    private var next = 1

    public init() {}

    public mutating func number(for key: AnyHashable) -> Int {
        if let known = assigned[key] { return known }
        let fresh = next
        next += 1
        assigned[key] = fresh
        return fresh
    }

    public mutating func forgetAll() {
        assigned.removeAll()
    }

    fileprivate mutating func forget(_ key: AnyHashable) {
        assigned.removeValue(forKey: key)
    }
}

public extension Numbering {
    /// A numbering with no way to drop a number. The absence is the whole type: declaring one makes
    /// forgetting impossible rather than a rule every caller must remember.
    struct Permanent {
        private var numbering = Numbering()

        public init() {}

        public mutating func number(for key: AnyHashable) -> Int {
            numbering.number(for: key)
        }
    }
}

extension Numbering {
    /// A numbering whose numbers also go stale on their own, for things that announce no departure.
    /// The stream hands an identity out again once it is finished with it, so a number kept for
    /// ever would come to stand for something else. When one is old enough is the caller's to say.
    struct Expiring {
        private var numbering = Numbering()
        private var seen: [AnyHashable: Instant] = [:]

        init() {}

        mutating func number(for key: AnyHashable, at time: Instant) -> Int {
            seen[key] = time
            return numbering.number(for: key)
        }

        mutating func forgetAnythingNotSeen(since time: Instant) {
            for (key, last) in seen where last < time {
                numbering.forget(key)
                seen.removeValue(forKey: key)
            }
        }

        mutating func forgetAll() {
            numbering.forgetAll()
            seen.removeAll()
        }
    }
}
