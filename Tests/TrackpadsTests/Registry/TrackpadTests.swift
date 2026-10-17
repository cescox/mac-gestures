import Foundation
import Testing

@testable import Trackpads

@Suite struct TrackpadTests {
    @Test func anEntryWithoutAMultitouchIDIsNotATrackpad() {
        #expect(Trackpad(properties: ["Product": "Magic Trackpad"]) == nil)
    }

    /// At least one shipping Magic Trackpad reports an empty product name.
    @Test func anEmptyProductNameReadsAsNoName() {
        let trackpad = Trackpad(properties: ["Multitouch ID": NSNumber(value: 1), "Product": ""])

        #expect(trackpad?.productName == nil)
    }

    @Test func theFieldsAnEntryOmitsReadAsNil() {
        let trackpad = Trackpad(properties: ["Multitouch ID": NSNumber(value: 2)])

        #expect(trackpad?.id == 2)
        #expect(trackpad?.productName == nil)
        #expect(trackpad?.transport == nil)
        #expect(trackpad?.serialNumber == nil)
        #expect(trackpad?.vendorID == nil)
        #expect(trackpad?.productID == nil)
        #expect(trackpad?.surfaceWidth == nil)
        #expect(trackpad?.surfaceHeight == nil)
    }

    @Test func aFullEntryIsReadThrough() {
        let trackpad = Trackpad(properties: [
            "Multitouch ID": NSNumber(value: UInt64(0x1234_5678_9ABC)),
            "Product": "Magic Trackpad",
            "Transport": "Bluetooth",
            "SerialNumber": "a1-b2-c3-d4-e5-f6",
            "VendorID": NSNumber(value: 1452),
            "ProductID": NSNumber(value: 613),
            "Sensor Surface Width": NSNumber(value: 15_700),
            "Sensor Surface Height": NSNumber(value: 9_700),
        ])

        #expect(trackpad?.id == 0x1234_5678_9ABC)
        #expect(trackpad?.productName == "Magic Trackpad")
        #expect(trackpad?.transport == "Bluetooth")
        #expect(trackpad?.serialNumber == "a1-b2-c3-d4-e5-f6")
        #expect(trackpad?.vendorID == 1452)
        #expect(trackpad?.productID == 613)
        #expect(trackpad?.surfaceWidth == 15_700)
        #expect(trackpad?.surfaceHeight == 9_700)
    }

    /// The registry states the surface in hundredths of a millimetre.
    @Test func theSurfaceIsReadAsHundredthsOfAMillimetre() throws {
        let builtIn = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 1),
            "Sensor Surface Width": NSNumber(value: 15_780),
            "Sensor Surface Height": NSNumber(value: 9_780),
        ]))

        let width = try #require(builtIn.width)
        let height = try #require(builtIn.height)

        #expect(abs(width.value - 157.8) < 0.001)
        #expect(abs(height.value - 97.8) < 0.001)
    }

    @Test func aSurfaceTheRegistryOmitsIsNotMeasured() throws {
        let unmeasured = try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: 2)]))

        #expect(unmeasured.width == nil)
        #expect(unmeasured.height == nil)
    }

    /// A zero is refused: it would draw and divide as nothing.
    @Test func aSurfaceReportedWithNoHeightIsNotMeasured() throws {
        let impossible = try #require(Trackpad(properties: [
            "Multitouch ID": NSNumber(value: 3),
            "Sensor Surface Width": NSNumber(value: 15_600),
            "Sensor Surface Height": NSNumber(value: 0),
        ]))

        #expect(impossible.height == nil)
    }
}
