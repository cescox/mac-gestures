import Foundation

/// Hands out numbers standing in for the touch stream's opaque identity objects.
///
/// Keyed with `isEqual:`, never on the object itself: the stream may hand out a fresh object
/// for the same contact on every event.
struct Numbering {
    private var assigned: [Key: Int] = [:]
    private var next = 1

    var isEmpty: Bool { assigned.isEmpty }

    mutating func number(for object: NSObject) -> Int {
        let key = Key(object)
        if let known = assigned[key] { return known }
        let fresh = next
        next += 1
        assigned[key] = fresh
        return fresh
    }

    mutating func forget(_ object: NSObject) {
        assigned.removeValue(forKey: Key(object))
    }

    /// The count carries on rather than restarting: a restarted count would hand a retired number
    /// to something else while a reader still held the old one.
    mutating func forgetAll() {
        assigned.removeAll()
    }

    private struct Key: Hashable {
        let object: NSObject
        init(_ object: NSObject) { self.object = object }
        static func == (a: Key, b: Key) -> Bool { a.object.isEqual(b.object) }
        func hash(into hasher: inout Hasher) { hasher.combine(object.hash) }
    }
}
