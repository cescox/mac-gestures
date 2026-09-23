import Foundation
import Testing

@testable import Trackpads

/// What the sensor announces, and nothing else: what each forget costs is pinned in
/// `SamplingTests`.
@Suite @MainActor struct TrackpadSensorTests {
    @Test func forgettingTrackpadsIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _, _, _ in }, notice: { notices.append($0) })

        sensor.forgetTrackpads()

        #expect(notices == [.trackpadsForgotten])
    }

    @Test func aTrackpadLeavingIsAnnouncedWithoutForgetting() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _, _, _ in }, notice: { notices.append($0) })

        sensor.trackpadLeft()

        #expect(notices == [.trackpadLeft])
    }

    /// Announced as what it dropped, the touches and never the trackpads, so only a touch-keyed
    /// reader acts.
    @Test func aGapInTheStreamIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _, _, _ in }, notice: { notices.append($0) })

        sensor.tapReenabled()

        #expect(notices == [.tapReenabled])
    }

    /// Unannounced, every caller of `stop` owes a second rule beside the call.
    @Test func stoppingIsAnnounced() {
        var notices: [Notice] = []
        let sensor = TrackpadSensor(report: { _, _, _ in }, notice: { notices.append($0) })

        sensor.stop()

        #expect(notices == [.trackpadsForgotten])
    }
}
