import AppKit
import Foundation
import Recognition

extension Instant {
    /// An event's own timestamp, read through `NSEvent` to share the touch reports' clock. Never
    /// read a clock here: that is when the callback ran.
    init(_ event: CGEvent) {
        self.init(NSEvent(cgEvent: event)?.timestamp ?? ProcessInfo.processInfo.systemUptime)
    }
}
