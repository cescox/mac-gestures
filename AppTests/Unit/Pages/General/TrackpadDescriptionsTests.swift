import Foundation
import Recognition
import Trackpads
import Testing

/// What General says about each trackpad it lists: name, attachment, the line under it, and order.
/// The decision is asserted, never its spelling, except `Bluetooth`, `USB` and the line under the
/// name. Trackpads are built by hand through the registry initialiser.
@Suite struct TrackpadDescriptionsTests {
    // MARK: - What a trackpad is called

    /// The built-in trackpad calls itself *Apple Internal Keyboard / Trackpad*, which names the
    /// service rather than the thing under your hands.
    @Test func theBuiltInTrackpadIsNamedForBeingBuiltInRatherThanForWhatItCallsItself() throws {
        let builtIn = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 1),
            "Product": "Apple Internal Keyboard / Trackpad",
            "Transport": "SPI",
        ]))

        #expect(TrackpadName(of: builtIn) == .builtIn)
    }

    @Test func anExternalTrackpadThatNamesItselfIsCalledThat() throws {
        let named = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 2),
            "Product": "Magic Trackpad 2",
            "Transport": "Bluetooth",
        ]))

        #expect(TrackpadName(of: named) == .reported("Magic Trackpad 2"))
    }

    /// At least one shipping Magic Trackpad reports an empty product name, so its product ID is the
    /// only thing that identifies it.
    @Test func aTrackpadThatReportsNoNameIsRecognisedByItsProductID() throws {
        let anonymous = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 3),
            "Transport": "Bluetooth",
            "ProductID": NSNumber(value: 0x0265),
        ]))

        #expect(TrackpadName(of: anonymous) == .magicTrackpad)
    }

    @Test func aTrackpadNothingIdentifiesIsCalledOnlyATrackpad() throws {
        let stranger = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 5),
            "Transport": "USB",
            "ProductID": NSNumber(value: 0x9999),
        ]))

        #expect(TrackpadName(of: stranger) == .unknown)
    }

    @Test(arguments: [0x030E, 0x0265, 0x0324])
    func everyKnownMagicTrackpadProductIDIsRecognised(productID: Int) throws {
        let trackpad = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 6),
            "Transport": "Bluetooth",
            "ProductID": NSNumber(value: productID),
        ]))

        #expect(TrackpadName(of: trackpad) == .magicTrackpad)
    }

    // MARK: - How a trackpad is attached

    /// A built-in trackpad's name already says it is built in, and `SPI` is a bus, not a plug.
    @Test func theBuiltInTrackpadSaysNothingAboutHowItIsAttached() throws {
        let builtIn = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 1),
            "Transport": "SPI",
        ]))

        #expect(builtIn.connection == nil)
    }

    @Test(arguments: [("Bluetooth", "Bluetooth"), ("USB", "USB")])
    func anExternalTrackpadSaysWhichWayItIsAttached(transport: String, expected: String) throws {
        let external = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 2),
            "Transport": transport,
        ]))

        #expect(external.connection == expected)
    }

    @Test func aTransportWithNoWordForItIsLeftUnsaid() throws {
        let odd = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 3),
            "Transport": "SomeBusNobodyHasSeen",
        ]))

        #expect(odd.connection == nil)
    }

    @Test func aTrackpadThatReportsNoTransportSaysNothingAboutOne() throws {
        let silent = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 4)]))

        #expect(silent.connection == nil)
    }

    // MARK: - The line under the name

    @Test func anExternalTrackpadsCaptionJoinsItsConnectionAndItsSize() throws {
        let external = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 2),
            "Transport": "Bluetooth",
            "Sensor Surface Width": NSNumber(value: 15_790),
            "Sensor Surface Height": NSNumber(value: 9_820),
        ]))

        #expect(external.caption == "Bluetooth · 158 × 98 mm")
    }

    @Test func theBuiltInTrackpadsCaptionIsItsSizeAlone() throws {
        let builtIn = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 1),
            "Transport": "SPI",
            "Sensor Surface Width": NSNumber(value: 15_790),
            "Sensor Surface Height": NSNumber(value: 9_820),
        ]))

        #expect(builtIn.caption == "158 × 98 mm")
    }

    @Test func aTrackpadWithNeitherHasNoCaption() throws {
        let silent = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 4)]))

        #expect(silent.caption == nil)
    }

    // MARK: - The order they are listed in

    /// The machine's own trackpad leads: it is the one still there when everything else is
    /// unplugged.
    @Test func theBuiltInTrackpadIsListedFirstHoweverTheRegistryAnswered() throws {
        let external = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 1),
            "Transport": "Bluetooth",
        ]))
        let builtIn = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 2),
            "Transport": "SPI",
        ]))

        #expect(Trackpad.inListOrder([external, builtIn]).map(\.id) == [2, 1])
    }

    /// IOKit's enumeration order promises nothing; two trackpads must not swap places between
    /// readings.
    @Test func externalTrackpadsAreListedInAnOrderThatDoesNotMoveBetweenReadings() throws {
        let later = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 90),
            "Transport": "Bluetooth",
        ]))
        let earlier = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 20),
            "Transport": "USB",
        ]))

        #expect(Trackpad.inListOrder([later, earlier]).map(\.id) == [20, 90])
        #expect(Trackpad.inListOrder([earlier, later]).map(\.id) == [20, 90])
    }
}
