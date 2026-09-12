import AppKit
import Clocks
import Foundation
import Recognition
import Recordings
import Testing
import Trackpads

/// What closing the settings window leaves behind. The app is a login item, so a window that
/// stayed alive would draw its pad at the display's refresh rate, unseen, for weeks. Closing
/// cannot be asked here; what is checked is the state a close leaves: a window nobody holds.
@MainActor @Suite struct ClosedWindowTests {
    @Test func aWindowNobodyHoldsIsFreed() {
        let parts = WindowParts()

        #expect(isFreed { parts.window() })
    }
}
