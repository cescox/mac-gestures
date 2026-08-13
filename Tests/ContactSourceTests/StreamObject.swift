import Foundation

/// Stands in for the objects `NSTouch` reports for `identity` and `device`: equal by value, never
/// by pointer, so a test can hand the source the same finger across frames.
final class StreamObject: NSObject {
    private let value: Int

    init(_ value: Int) { self.value = value }

    override func isEqual(_ object: Any?) -> Bool { (object as? StreamObject)?.value == value }
    override var hash: Int { value }
}
