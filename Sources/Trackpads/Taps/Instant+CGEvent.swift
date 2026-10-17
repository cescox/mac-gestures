import AppKit
import Foundation
import Recognition

extension Instant {
    /// An event's own timestamp, read through `NSEvent` to share the touch reports' clock, or nil
    /// where it cannot be read. Never read a clock here: that is when the callback ran.
    init?(_ event: CGEvent) {
        guard let bridged = NSEvent(cgEvent: event) else { return nil }
        self.init(bridged.timestamp)
    }
}
