import Foundation
import Trackpads
import Recognition
import Testing

/// What the debug section's state line says, read as the values `lines` answers.
@MainActor
@Suite struct DebugSummaryTests {
    @Test func switchedOffSaysSo() {
        #expect(DebugSummary().lines(state: .switchedOff, attached: []).state == "Off")
    }

    @Test func aMissingPermissionSaysThereIsNoTap() {
        #expect(DebugSummary().lines(state: .permissionMissing, attached: []).state
            == "No tap without the permission")
    }

    @Test func aTapThatIsNotRunningSaysItWouldNotStart() {
        #expect(DebugSummary().lines(state: .notStarted, attached: []).state
            == "The tap would not start")
    }

    @Test func listeningWithNothingArrivedSaysSo() {
        #expect(DebugSummary().lines(state: .watching, attached: []).state == "No contacts yet")
    }

    @Test(arguments: [
        (1, "2 touches from 1 of 1 trackpad"),
        (2, "2 touches from 1 of 2 trackpads"),
    ])
    func contactsArrivedAreCountedAgainstTheTrackpadsAttached(attached: Int, line: String) {
        let debug = DebugSummary()
        debug.record(.touches([touch(1), touch(2)]))
        let trackpads = (1...attached).map { Trackpad(id: UInt64($0)) }

        #expect(debug.lines(state: .watching, attached: trackpads).state == line)
    }

    private func touch(_ identity: Int) -> Touch {
        Touch(
            identity: identity, trackpad: 1, point: Point(x: 0.5, y: 0.5), phase: .began,
            size: .anyTrackpad)
    }
}
