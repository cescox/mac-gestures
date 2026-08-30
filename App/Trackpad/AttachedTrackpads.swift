import Foundation
import IOKit
import Observation

/// The trackpads attached right now, kept current: the registry is read again whenever one comes or
/// goes. Both IOKit notifications, since arrival and termination match separately. Its own watch,
/// not `TrackpadDepartures`: what a page shows must not move with when the engine renumbers.
@MainActor
@Observable
final class AttachedTrackpads {
    private(set) var trackpads: [Trackpad] = []

    // `nonisolated(unsafe)` because `deinit` is not isolated and must release these; touched only
    // in `init` and `deinit`. Plain `nonisolated` does not build here: `@Observable` expands each
    // into a mutable stored property, so the compiler's "has no effect" warning is wrong.
    private nonisolated(unsafe) var port: IONotificationPortRef?
    private nonisolated(unsafe) var arrivals: io_iterator_t = 0
    private nonisolated(unsafe) var departures: io_iterator_t = 0

    init() {
        read()

        // Nil leaves nothing watching: the list is then only as current as its last `read()`.
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        self.port = port
        IONotificationPortSetDispatchQueue(port, .main)
        watch(kIOFirstMatchNotification, on: port, into: &arrivals)
        watch(kIOTerminatedNotification, on: port, into: &departures)
    }

    /// Reads the registry now. Public because the watch can fail to register, and then only
    /// this keeps the list current.
    func read() {
        trackpads = Trackpad.inListOrder(Trackpad.all())
    }

    private func watch(_ kind: String, on port: IONotificationPortRef, into iterator: inout io_iterator_t) {
        guard IOServiceAddMatchingNotification(
            port,
            kind,
            IOServiceMatching("AppleMultitouchDevice"),
            { context, iterator in
                drain(iterator) { _ in }
                guard let context else { return }
                MainActor.assumeIsolated {
                    Unmanaged<AttachedTrackpads>.fromOpaque(context).takeUnretainedValue().read()
                }
            },
            Unmanaged.passUnretained(self).toOpaque(),
            &iterator
        ) == KERN_SUCCESS else { return }

        // Mandatory, not bookkeeping: an iterator left undrained never fires again.
        drain(iterator) { _ in }
    }

    deinit {
        if arrivals != 0 { IOObjectRelease(arrivals) }
        if departures != 0 { IOObjectRelease(departures) }
        if let port { IONotificationPortDestroy(port) }
    }
}
