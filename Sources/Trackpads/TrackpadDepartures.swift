import Foundation
import IOKit

/// Notices trackpads leaving. The touch stream gives no departure notice, so the registry's is the
/// only signal that a trackpad number now stands for nothing.
@MainActor
final class TrackpadDepartures {
    // `nonisolated(unsafe)` because `deinit` is not isolated and must release these.
    private nonisolated(unsafe) let port: IONotificationPortRef
    private nonisolated(unsafe) var iterator: io_iterator_t = 0
    fileprivate let departed: @MainActor () -> Void

    /// Nil if the notification could not be registered, in which case nothing is watching.
    init?(departed: @escaping @MainActor () -> Void) {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return nil }
        self.port = port
        self.departed = departed

        IONotificationPortSetDispatchQueue(port, .main)
        let this = Unmanaged.passUnretained(self).toOpaque()

        // Nothing is released on the failure path below: every stored property is initialised by
        // here, so `deinit` runs even when this returns nil.
        guard IOServiceAddMatchingNotification(
            port,
            kIOTerminatedNotification,
            IOServiceMatching("AppleMultitouchDevice"),
            { context, iterator in
                drain(iterator)
                guard let context else { return }
                MainActor.assumeIsolated {
                    Unmanaged<TrackpadDepartures>.fromOpaque(context).takeUnretainedValue().departed()
                }
            },
            this,
            &iterator
        ) == KERN_SUCCESS else { return nil }

        // Mandatory, not bookkeeping: an iterator left undrained never fires again.
        drain(iterator)
    }

    deinit {
        if iterator != 0 { IOObjectRelease(iterator) }
        IONotificationPortDestroy(port)
    }
}

/// Empties an IOKit iterator, releasing every service in it.
private func drain(_ iterator: io_iterator_t) {
    while case let service = IOIteratorNext(iterator), service != 0 {
        IOObjectRelease(service)
    }
}
