import Foundation
import Recognition
import Trackpads


/// What General calls a trackpad: the identification, before anything spells it. Kept apart from
/// how it reads, so a test pins the identification and a translator moves the words.
enum TrackpadName: Equatable {
    /// The machine's own, told apart by how it is attached: it calls itself *Apple Internal
    /// Keyboard / Trackpad*, which names the service, not the trackpad.
    case builtIn
    /// The name the trackpad reports, taken at its word.
    case reported(String)
    /// Recognised by product ID, all a trackpad reporting no name leaves to go on.
    case magicTrackpad
    /// Attached and working, but nothing here identifies it.
    case unknown

    init(of trackpad: Trackpad) {
        if trackpad.isBuiltIn {
            self = .builtIn
        } else if let reported = trackpad.name {
            self = .reported(reported)
        } else if let productID = trackpad.productID, Self.magicTrackpads.contains(productID) {
            self = .magicTrackpad
        } else {
            self = .unknown
        }
    }

    /// Magic Trackpad product IDs. Match the product ID alone: a trackpad reports a different
    /// vendor over USB than over Bluetooth, so a vendor check would reject real ones. An unlisted
    /// ID must fall through to a name that claims no model.
    private static let magicTrackpads: Set<Int> = [0x030E, 0x0265, 0x0324]
}

extension TrackpadName {
    var text: String {
        switch self {
        case .builtIn:
            String(
                localized: "Built-in Trackpad",
                comment: "Names the machine's own trackpad in General's list of them."
            )
        case let .reported(name):
            name
        case .magicTrackpad:
            // A product name, kept out of the catalog as the app's name is.
            "Magic Trackpad"
        case .unknown:
            String(
                localized: "Trackpad",
                comment: """
                    Names a trackpad in General's list when nothing identifies which model it is. \
                    The plain noun on purpose — it is all that is actually known.
                    """
            )
        }
    }
}

extension Trackpad {
    /// How this trackpad is attached, in a word, or nothing where there is none. Our own word for
    /// each, never the registry's string passed through; an unknown transport is left unsaid.
    var connection: String? {
        switch transport {
        // Trademarks that go untranslated in every locale, so each is written out, not catalogued.
        case Transport.bluetooth: "Bluetooth"
        case Transport.usb: "USB"
        default: nil
        }
    }

    /// Connection and size, whichever there are.
    var caption: String? {
        let parts = [connection, measurement].compactMap { $0 }
        guard let first = parts.first else { return nil }
        guard let second = parts.dropFirst().first else { return first }
        return Display.joined(first, second)
    }

    /// Whole millimetres: the registry measures the sensor, which runs wider than the trackpad.
    private var measurement: String? {
        guard let millimetres else { return nil }
        return String(
            localized: "\(Int(millimetres.wide.value.rounded())) × \(Int(millimetres.high.value.rounded())) mm",
            comment: """
                A trackpad's size on its card in General, as "156 × 110 mm". Both values are whole \
                millimetres, width first.
                """
        )
    }

    /// Whether this is the machine's own trackpad.
    var isBuiltIn: Bool { transport == Transport.builtIn }

    /// The trackpads General shows, in order: the built-in one first. Sorted by the registry's own
    /// id, because IOKit's enumeration order promises nothing.
    static func inListOrder(_ trackpads: [Trackpad]) -> [Trackpad] {
        trackpads.sorted { ($0.isBuiltIn ? 0 : 1, $0.id) < ($1.isBuiltIn ? 0 : 1, $1.id) }
    }
}

/// The registry's own words for how a trackpad is attached.
private enum Transport {
    static let builtIn = "SPI"
    static let bluetooth = "Bluetooth"
    static let usb = "USB"
}
