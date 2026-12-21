import Foundation
import Testing

/// System Settings' own words, read from the pane wherever this macOS keeps them there.
@MainActor
@Suite struct SystemSettingsTests {
    nonisolated private static let isReadable = SystemSettings.trackpadName("GNAME_MISSIONCONTROL") != nil

    @Test(.enabled(if: isReadable)) func theTrackpadPaneIsReadInTheAppsLanguage() {
        #expect(SystemSettings.trackpadName("GNAME_MISSIONCONTROL") == "Mission Control")
    }

    @Test func aWordThePaneDoesNotHaveIsNil() {
        #expect(SystemSettings.trackpadName("NOT_A_KEY") == nil)
    }
}
