import Foundation
import Testing

@testable import TrackpadSensor

@Suite struct TrackpadTests {
    @Test func anEntryWithoutAMultitouchIDIsNotATrackpad() {
        #expect(Trackpad(properties: ["Product": "Magic Trackpad"]) == nil)
    }

    /// At least one shipping Magic Trackpad reports an empty product name.
    @Test func anEmptyProductNameReadsAsNoName() {
        let trackpad = Trackpad(properties: ["Multitouch ID": NSNumber(value: 1), "Product": ""])

        #expect(trackpad?.name == nil)
    }

    @Test func theFieldsAnEntryOmitsReadAsNil() {
        let trackpad = Trackpad(properties: ["Multitouch ID": NSNumber(value: 2)])

        #expect(trackpad?.id == 2)
        #expect(trackpad?.name == nil)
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
        #expect(trackpad?.name == "Magic Trackpad")
        #expect(trackpad?.transport == "Bluetooth")
        #expect(trackpad?.serialNumber == "a1-b2-c3-d4-e5-f6")
        #expect(trackpad?.vendorID == 1452)
        #expect(trackpad?.productID == 613)
        #expect(trackpad?.surfaceWidth == 15_700)
        #expect(trackpad?.surfaceHeight == 9_700)
    }
}
