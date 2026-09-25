import Foundation
import Recognition
import Trackpads
import Testing

/// What General says about each trackpad beyond its name: how it is attached, and the line under
/// it. Asserted as text in the source language, because `Bluetooth` and `USB` are names no
/// translation changes. Trackpads are written by hand: a test cannot attach hardware.
@Suite struct TrackpadCopyTests {
    // MARK: - How a trackpad is attached

    /// A built-in trackpad's name already says it is built in, and `SPI` is a bus nobody plugged
    /// in.
    @Test func theBuiltInTrackpadSaysNothingAboutHowItIsAttached() {
        let builtIn = Trackpad(id: 1, transport: Trackpad.Transport.builtIn)

        #expect(builtIn.connection == nil)
    }

    @Test(arguments: [("Bluetooth", "Bluetooth"), ("USB", "USB")])
    func anExternalTrackpadSaysWhichWayItIsAttached(transport: String, expected: String) {
        let external = Trackpad(id: 2, transport: transport)

        #expect(external.connection == expected)
    }

    @Test func aTransportWithNoWordForItIsLeftUnsaid() {
        let odd = Trackpad(id: 3, transport: "SomeBusNobodyHasSeen")

        #expect(odd.connection == nil)
    }

    @Test func aTrackpadThatReportsNoTransportSaysNothingAboutOne() {
        let silent = Trackpad(id: 4)

        #expect(silent.connection == nil)
    }

    // MARK: - The line under the name

    @Test func anExternalTrackpadsCaptionJoinsItsConnectionAndItsSize() {
        let external = Trackpad(
            id: 2,
            transport: Trackpad.Transport.bluetooth,
            surfaceWidth: 15_790,
            surfaceHeight: 9_820
        )

        #expect(external.caption == "Bluetooth · 158 × 98 mm")
    }

    @Test func theBuiltInTrackpadsCaptionIsItsSizeAlone() {
        let builtIn = Trackpad(
            id: 1,
            transport: Trackpad.Transport.builtIn,
            surfaceWidth: 15_790,
            surfaceHeight: 9_820
        )

        #expect(builtIn.caption == "158 × 98 mm")
    }

    @Test func aTrackpadWithNeitherHasNoCaption() {
        let silent = Trackpad(id: 4)

        #expect(silent.caption == nil)
    }
}
