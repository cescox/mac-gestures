import Foundation
import Testing

/// What the line under the version says.
@MainActor
@Suite struct VersionRowTests {
    @Test func aCheckNeverMadeSaysSo() {
        let caption = VersionRow.caption(lastCheck: nil, needsMoving: false, now: .now)

        #expect(caption == "Not checked yet")
    }

    /// Seconds would tick in a line read at a glance.
    @Test func aCheckJustMadeSaysJustNow() {
        let now = Date.now
        let caption = VersionRow.caption(
            lastCheck: now.addingTimeInterval(-30), needsMoving: false, now: now)

        #expect(caption == "Last checked just now")
    }

    @Test func aCheckMadeSaysWhen() {
        let now = Date.now
        let caption = VersionRow.caption(
            lastCheck: now.addingTimeInterval(-120), needsMoving: false, now: now)

        #expect(caption.hasPrefix("Last checked "))
        #expect(caption != "Last checked just now")
    }

    /// Before when it last checked: until it moves, no check can replace it.
    @Test func anAppThatCannotBeReplacedSaysToMoveIt() {
        let caption = VersionRow.caption(lastCheck: .now, needsMoving: true, now: .now)

        #expect(caption == "Move \(Bundle.main.name) to the Applications folder")
    }
}
