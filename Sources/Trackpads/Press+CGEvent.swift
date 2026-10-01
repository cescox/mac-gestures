import AppKit
import Foundation
import Recognition

extension Press {
    /// Timed the way a touch report is, by the event's own timestamp.
    init(_ event: CGEvent) {
        self.init(
            at: Instant(event),
            button: Int(event.getIntegerValueField(.mouseEventButtonNumber)),
            clicks: Int(event.getIntegerValueField(.mouseEventClickState)),
            flags: event.flags.rawValue
        )
    }
}
