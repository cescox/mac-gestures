import Foundation
import struct Trackpads.Trackpad

/// What General calls a trackpad, before `Trackpad.name` words it. Apart from the copy so a test
/// pins the identification and a translator moves the words.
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
        } else if let reported = trackpad.productName {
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
