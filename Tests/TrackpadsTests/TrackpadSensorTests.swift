import AppKit
import Foundation
import Testing

import Recognition

@testable import Trackpads

/// What the sensor announces, and nothing else: what each forget costs is pinned in
/// `SamplingTests`.
@Suite @MainActor struct TrackpadSensorTests {
    @Test func aTrackpadLeavingIsAnnouncedWithoutForgetting() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(stream: { _, _, _ in }, notice: { notices.append($0) })

        sensor.trackpadLeft()

        #expect(notices == [.trackpadLeft])
    }

    /// Announced as what it dropped, the touches and never the trackpads, so only a touch-keyed
    /// reader acts.
    @Test func aGapInTheStreamIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(stream: { _, _, _ in }, notice: { notices.append($0) })

        sensor.tapReenabled()

        #expect(notices == [.tapReenabled])
    }

    /// Unannounced, every caller of `stop` owes a second rule beside the call.
    @Test func stoppingIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(stream: { _, _, _ in }, notice: { notices.append($0) })

        sensor.stop()

        #expect(notices == [.trackpadsForgotten])
    }

    /// Discarded, they would read downstream as a trackpad that delivers nothing.
    @Test func touchesReportingNoDeviceShareOneTrackpadOfTheirOwn() {
        let none = TrackpadSensor.trackpad(of: nil)

        #expect(none == TrackpadSensor.trackpad(of: nil))
        #expect(none != TrackpadSensor.trackpad(of: StreamObject(1)))
    }

    @Test func aTrackpadIsTheSameWhicheverObjectNamesIt() {
        #expect(TrackpadSensor.trackpad(of: StreamObject(7)) == TrackpadSensor.trackpad(of: StreamObject(7)))
        #expect(TrackpadSensor.trackpad(of: StreamObject(7)) != TrackpadSensor.trackpad(of: StreamObject(8)))
    }

    /// A swapped pair in the table would show here rather than as a miscounted tap.
    @Test(arguments: [
        (NSTouch.Phase.began, Reading.Phase.began),
        (.moved, .moved),
        (.stationary, .stationary),
        (.ended, .ended),
        (.cancelled, .cancelled),
    ])
    func eachPhaseTheStreamReportsIsMappedToItsOwn(_ pair: (NSTouch.Phase, Reading.Phase)) {
        #expect(Reading.Phase(pair.0) == pair.1)
    }
}
