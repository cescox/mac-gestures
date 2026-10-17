import Foundation
import IOKit
import Testing

@testable import Trackpads

/// What a watch asks IOKit for, the only part a test can reach: registering needs a registry and
/// hearing needs somebody to unplug a trackpad.
@Suite @MainActor struct TrackpadWatchTests {
    @Test func arrivalsAskForTheFirstMatchNotification() {
        #expect(TrackpadWatch.Kinds.arrived.notifications == [kIOFirstMatchNotification])
    }

    @Test func departuresAskForTheTerminatedNotification() {
        #expect(TrackpadWatch.Kinds.departed.notifications == [kIOTerminatedNotification])
    }

    @Test func bothAreAskedForSeparately() {
        let both: TrackpadWatch.Kinds = [.arrived, .departed]
        #expect(both.notifications == [kIOFirstMatchNotification, kIOTerminatedNotification])
    }

    /// Answered before a port is ever created: a watch that never fires reads as one that failed.
    @Test func watchingForNothingIsNoWatchAtAll() {
        #expect(TrackpadWatch.Kinds().notifications.isEmpty)
        #expect(TrackpadWatch([]) {} == nil)
    }
}
