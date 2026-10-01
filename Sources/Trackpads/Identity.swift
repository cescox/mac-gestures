import Foundation

/// An object the stream reports for a touch or a trackpad, as a key. Compared with `isEqual:`,
/// never by the object: the stream may hand out a fresh object for the same contact on every event.
struct Identity: Hashable {
    let object: NSObject

    init(_ object: NSObject) { self.object = object }

    static func == (a: Identity, b: Identity) -> Bool { a.object.isEqual(b.object) }

    func hash(into hasher: inout Hasher) { hasher.combine(object.hash) }
}
