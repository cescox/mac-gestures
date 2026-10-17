import AppKit
import Foundation
import Recognition

extension Press {
    /// The press a button-down event states; its instant is `Instant(event)`.
    init(_ event: CGEvent) {
        self.init(
            button: Int(event.getIntegerValueField(.mouseEventButtonNumber)),
            clicks: Int(event.getIntegerValueField(.mouseEventClickState)),
            flags: event.flags.rawValue,
            pressure: event.getDoubleValueField(.mouseEventPressure),
            subtype: Int(event.getIntegerValueField(.mouseEventSubtype)),
            sourceProcess: Int(event.getIntegerValueField(.eventSourceUnixProcessID)),
            sourceState: Int(event.getIntegerValueField(.eventSourceStateID)),
            sourceUserData: Int(event.getIntegerValueField(.eventSourceUserData))
        )
    }
}
