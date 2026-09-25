import Foundation
import Recognition
import Trackpads
import Testing

/// The order General lists the attached trackpads in. Trackpads are written by hand: a test cannot
/// attach hardware.
@Suite struct TrackpadCardsTests {
    @Test func theBuiltInTrackpadIsListedFirstHoweverTheRegistryAnswered() {
        let external = Trackpad(id: 1, transport: Trackpad.Transport.bluetooth)
        let builtIn = Trackpad(id: 2, transport: Trackpad.Transport.builtIn)

        #expect(Trackpad.inListOrder([external, builtIn]).map(\.id) == [2, 1])
    }

    /// IOKit's enumeration order promises nothing; two trackpads must not swap places between
    /// readings.
    @Test func externalTrackpadsAreListedInAnOrderThatDoesNotMoveBetweenReadings() {
        let later = Trackpad(id: 90, transport: Trackpad.Transport.bluetooth)
        let earlier = Trackpad(id: 20, transport: Trackpad.Transport.usb)

        #expect(Trackpad.inListOrder([later, earlier]).map(\.id) == [20, 90])
        #expect(Trackpad.inListOrder([earlier, later]).map(\.id) == [20, 90])
    }
}
