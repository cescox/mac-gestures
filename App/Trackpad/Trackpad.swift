import Foundation
import IOKit
import Recognition

/// One trackpad as the IORegistry describes it, whether or not anything is touching it.
///
/// Nothing joins it to the touch stream, so a `TrackpadNumber` can never become one of these.
/// Fields but `id` are optional: a built-in trackpad reports no serial, some Magic ones no name.
struct Trackpad: Sendable {
    /// The registry's own identifier for the device.
    let id: UInt64
    let name: String?
    /// `SPI` for a built-in trackpad, `Bluetooth` or `USB` for an external one.
    let transport: String?
    /// The Bluetooth address, where there is one.
    let serialNumber: String?
    let vendorID: Int?
    let productID: Int?
    /// The sensor surface, in hundredths of a millimetre, as the registry states it.
    let surfaceWidth: Int?
    let surfaceHeight: Int?

    /// The sensor's size, or nil where the registry states none. Not a `Size`: the sensor is
    /// slightly wider than the area the stream reports, so positions converted through it drift.
    var millimetres: (wide: Millimetres, high: Millimetres)? {
        guard let surfaceWidth, let surfaceHeight, surfaceWidth > 0, surfaceHeight > 0 else { return nil }
        return (Millimetres(Double(surfaceWidth) / 100), Millimetres(Double(surfaceHeight) / 100))
    }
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
    static func all() -> [Trackpad] {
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

/// Empties an IOKit iterator, handing each service to `visit` and releasing every one.
private func drain(_ iterator: io_iterator_t, each visit: (io_service_t) -> Void) {
    while case let service = IOIteratorNext(iterator), service != 0 {
        visit(service)
        IOObjectRelease(service)
    }
}
