import Foundation
import IOKit

/// Notices trackpads arriving in the IORegistry and leaving it. The touch stream gives no such
/// notice: a trackpad that has gone just stops appearing.
///
/// Release it on the main actor only: the notice holds an unretained pointer to it, and a deinit
/// deferred elsewhere leaves a window for a notice to arrive. One instance per reason to watch.
@MainActor
final class TrackpadWatch {
    /// Which changes the caller hears about: the sensor must not hear arrivals, or a second
    /// trackpad plugged in would read as a departure.
    struct Kinds: OptionSet, Sendable {
        let rawValue: Int
        init(rawValue: Int) { self.rawValue = rawValue }

        static let arrived = Kinds(rawValue: 1 << 0)
        static let departed = Kinds(rawValue: 1 << 1)

        /// IOKit's name for each kind in this set.
        var notifications: [String] {
            var names: [String] = []
            if contains(.arrived) { names.append(kIOFirstMatchNotification) }
            if contains(.departed) { names.append(kIOTerminatedNotification) }
            return names
        }
    }

    private let port: IONotificationPortRef
    private var iterators: [io_iterator_t] = []
    private let changed: @MainActor () -> Void

    /// Nil if any requested notification could not be registered: all or nothing, so no caller
    /// is silently wrong in one direction only.
    init?(_ kinds: Kinds, changed: @escaping @MainActor () -> Void) {
        guard !kinds.isEmpty, let port = IONotificationPortCreate(kIOMainPortDefault) else { return nil }
        self.port = port
        self.changed = changed

        // Delivery on the main queue is what lets the callback assume the main actor.
        IONotificationPortSetDispatchQueue(port, .main)

        // Release nothing on failure: every property is set by here, so `deinit` runs anyway.
        for notification in kinds.notifications {
            guard let iterator = watch(notification) else { return nil }
            iterators.append(iterator)
        }
    }

    /// Registers one notification, or nil if IOKit refuses it.
    private func watch(_ notification: String) -> io_iterator_t? {
        var iterator: io_iterator_t = 0
        guard IOServiceAddMatchingNotification(
            port,
            notification,
            Trackpad.matching(),
            { context, iterator in
                drain(iterator)
                guard let context else { return }
                MainActor.assumeIsolated {
                    Unmanaged<TrackpadWatch>.fromOpaque(context).takeUnretainedValue().changed()
                }
            },
            Unmanaged.passUnretained(self).toOpaque(),
            &iterator
        ) == KERN_SUCCESS else { return nil }

        // Mandatory, not bookkeeping: an iterator left undrained never fires again. This first
        // pass is the trackpads already attached, which the caller reads for itself.
        drain(iterator)
        return iterator
    }

    /// `isolated`, so the port is destroyed on the queue it delivers on.
    isolated deinit {
        for iterator in iterators { IOObjectRelease(iterator) }
        IONotificationPortDestroy(port)
    }
}
