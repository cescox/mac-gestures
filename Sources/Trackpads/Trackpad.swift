import Foundation
import IOKit
import Recognition

/// One trackpad as the IORegistry describes it, whether or not anything is touching it. Nothing
/// joins this to the touch stream: `NSTouch.device` is opaque, so a `TrackpadNumber` can never
/// become one of these. A built-in trackpad reports no serial number, and at least one Magic
/// Trackpad reports an empty product name.
public struct Trackpad: Sendable {
    /// The registry's own identifier for the device.
    public let id: UInt64
    /// What the trackpad calls itself, from the registry's "Product" key.
    public let productName: String?
    /// How it is attached, in one of `Transport`'s words.
    public let transport: String?
    /// The Bluetooth address, where there is one.
    public let serialNumber: String?
    public let vendorID: Int?
    public let productID: Int?
    /// The sensor surface, in hundredths of a millimetre, as the registry states it.
    public let surfaceWidth: Int?
    public let surfaceHeight: Int?

    public init(
        id: UInt64,
        productName: String? = nil,
        transport: String? = nil,
        serialNumber: String? = nil,
        vendorID: Int? = nil,
        productID: Int? = nil,
        surfaceWidth: Int? = nil,
        surfaceHeight: Int? = nil
    ) {
        self.id = id
        self.productName = productName
        self.transport = transport
        self.serialNumber = serialNumber
        self.vendorID = vendorID
        self.productID = productID
        self.surfaceWidth = surfaceWidth
        self.surfaceHeight = surfaceHeight
    }

    /// The sensor's size, or nil where the registry states none. Not a `Size`: the sensor is
    /// slightly wider than the area the stream reports, so positions converted through it drift.
    public var millimetres: (wide: Millimetres, high: Millimetres)? {
        guard let surfaceWidth, let surfaceHeight, surfaceWidth > 0, surfaceHeight > 0 else { return nil }
        return (Millimetres(Double(surfaceWidth) / 100), Millimetres(Double(surfaceHeight) / 100))
    }

    /// Whether this is the machine's own trackpad.
    public var isBuiltIn: Bool { transport == Transport.builtIn }

    /// The registry's words for how a trackpad is attached.
    public enum Transport {
        public static let builtIn = "SPI"
        public static let bluetooth = "Bluetooth"
        public static let usb = "USB"
    }
}

extension Trackpad {
    /// Reads one registry entry, or nil if it carries no `Multitouch ID`.
    init?(properties entry: [String: Any]) {
        guard let id = (entry["Multitouch ID"] as? NSNumber)?.uint64Value else { return nil }
        self.init(
            id: id,
            productName: (entry["Product"] as? String).flatMap { $0.isEmpty ? nil : $0 },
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
        guard IOServiceGetMatchingServices(kIOMainPortDefault, trackpadMatching(), &iterator) == KERN_SUCCESS else {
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

/// What the registry calls a trackpad; every reader and watch here must match on this.
func trackpadMatching() -> CFMutableDictionary {
    IOServiceMatching("AppleMultitouchDevice")
}

/// Empties an IOKit iterator, handing each service to `visit` and releasing every one.
func drain(_ iterator: io_iterator_t, each visit: (io_service_t) -> Void = { _ in }) {
    while case let service = IOIteratorNext(iterator), service != 0 {
        visit(service)
        IOObjectRelease(service)
    }
}
