import Foundation

/// Stands in for the objects `NSTouch` reports as `identity` and `device`: equal by value, never by
/// pointer, so two built from one value are the same contact.
final class StreamObject: NSObject {
    private let value: Int

    init(_ value: Int) { self.value = value }

    override func isEqual(_ object: Any?) -> Bool { (object as? StreamObject)?.value == value }
    override var hash: Int { value }
}
