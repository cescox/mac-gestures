import Foundation
import IOKit

/// One trackpad as the IORegistry describes it, whether or not anything is touching it.
/// Nothing joins this to the touch stream, which only has an opaque `device`, so anything
/// needing both carries both. Every field but `id` is optional: a built-in trackpad reports no
/// serial number, and at least one Magic Trackpad an empty product name.
public struct Trackpad: Sendable {
    /// The registry's own identifier for the device.
    public let id: UInt64
    public let name: String?
    /// `SPI` for a built-in trackpad, `Bluetooth` or `USB` for an external one.
    public let transport: String?
    /// The Bluetooth address, where there is one.
    public let serialNumber: String?
    public let vendorID: Int?
    public let productID: Int?
    /// The sensor surface in an undocumented unit, left raw: converting to a `Size` would assert a
    /// unit nobody has confirmed.
    public let surfaceWidth: Int?
    public let surfaceHeight: Int?
}

extension Trackpad {
    /// Reads one registry entry, or nil if it carries no `Multitouch ID`.
    init?(properties entry: [String: Any]) {
        guard let id = (entry["Multitouch ID"] as? NSNumber)?.uint64Value else { return nil }
        self.init(
            id: id,
            name: (entry["Product"] as? String).flatMap { $0.isEmpty ? nil : $0 },
            transport: entry["Transport"] as? String,
            serialNumber: entry["SerialNumber"] as? String,
            vendorID: (entry["VendorID"] as? NSNumber)?.intValue,
            productID: (entry["ProductID"] as? NSNumber)?.intValue,
            surfaceWidth: (entry["Sensor Surface Width"] as? NSNumber)?.intValue,
            surfaceHeight: (entry["Sensor Surface Height"] as? NSNumber)?.intValue
        )
    }

    /// The trackpads attached now, from read-only IORegistry properties; no HID device is opened.
    public static func all() -> [Trackpad] {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("AppleMultitouchDevice")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var found: [Trackpad] = []
        drain(iterator) { service in
            var properties: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let entry = properties?.takeRetainedValue() as? [String: Any],
                  let trackpad = Trackpad(properties: entry)
            else { return }
            found.append(trackpad)
        }
        return found
    }
}

/// Notices trackpads leaving. The touch stream gives no departure notice: a gone trackpad simply
/// stops appearing, and the registry is the only source of one.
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

/// Empties an IOKit iterator, handing each service to `visit` and releasing every one.
private func drain(_ iterator: io_iterator_t, each visit: (io_service_t) -> Void = { _ in }) {
    while case let service = IOIteratorNext(iterator), service != 0 {
        visit(service)
        IOObjectRelease(service)
    }
}
