import Foundation
import Recognition
import Trackpads
import Testing

/// Which of four answers General gives for what a trackpad is called. The decision is asserted,
/// never its copy. Trackpads are written by hand: a test cannot attach hardware.
@Suite struct TrackpadNameTests {
    /// The built-in trackpad calls itself *Apple Internal Keyboard / Trackpad*, which names the
    /// service rather than the thing under your hands.
    @Test func theBuiltInTrackpadIsNamedForBeingBuiltInRatherThanForWhatItCallsItself() {
        let builtIn = Trackpad(
            id: 1,
            productName: "Apple Internal Keyboard / Trackpad",
            transport: Trackpad.Transport.builtIn
        )

        #expect(TrackpadName(of: builtIn) == .builtIn)
    }

    @Test func anExternalTrackpadThatNamesItselfIsCalledThat() {
        let named = Trackpad(
            id: 2,
            productName: "Magic Trackpad 2",
            transport: Trackpad.Transport.bluetooth
        )

        #expect(TrackpadName(of: named) == .reported("Magic Trackpad 2"))
    }

    /// At least one shipping Magic Trackpad reports an empty product name, so its product ID is the
    /// only thing that identifies it.
    @Test func aTrackpadThatReportsNoNameIsRecognisedByItsProductID() {
        let anonymous = Trackpad(id: 3, transport: Trackpad.Transport.bluetooth, productID: 0x0265)

        #expect(TrackpadName(of: anonymous) == .magicTrackpad)
    }

    @Test func aTrackpadNothingIdentifiesIsCalledOnlyATrackpad() {
        let stranger = Trackpad(id: 5, transport: Trackpad.Transport.usb, productID: 0x9999)

        #expect(TrackpadName(of: stranger) == .unknown)
    }

    @Test(arguments: [0x030E, 0x0265, 0x0324])
    func everyKnownMagicTrackpadProductIDIsRecognised(productID: Int) {
        let trackpad = Trackpad(
            id: 6,
            transport: Trackpad.Transport.bluetooth,
            productID: productID
        )

        #expect(TrackpadName(of: trackpad) == .magicTrackpad)
    }
}
