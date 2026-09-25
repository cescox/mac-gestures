import Foundation
import Recognition
import Trackpads

/// A trackpad's copy on General: its name, how it is attached, and the line under the name.
extension Trackpad {
    /// What General calls this trackpad.
    var name: String {
        switch TrackpadName(of: self) {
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

    /// How this trackpad is attached, in our own word for it rather than the registry's string,
    /// or nil where there is none.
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
        return Separator.drawn(first, second)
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
}
