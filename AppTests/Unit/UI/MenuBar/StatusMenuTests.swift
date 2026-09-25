import AppKit
import Foundation
import Recordings
import Testing

/// What the status menu offers, in what order, and what it does not. Written against the menu
/// `StatusMenu` fills, so the UI suite keeps only what needs a running app. A release build's
/// missing debug tools are decided outside this target; this checks nil ones add nothing.
@MainActor @Suite struct StatusMenuTests {
    // MARK: - Order

    @Test func theHeaderIsFirstAndCarriesTheSwitch() {
        let menu = filledMenu()

        #expect(menu.items.first?.view is StatusMenuHeader)
        #expect(titles(of: menu).last == "Quit")
    }

    /// The state line says what is wrong, and nothing repeats it.
    @Test func aMissingPermissionIsRemediedDirectlyUnderTheHeader() throws {
        let titles = titles(of: filledMenu(isOn: true, isAllowed: false))

        let remedy = try #require(titles.firstIndex(of: AccessibilityPermission.remedy))
        let settings = try #require(titles.firstIndex(of: "Settings…"))

        #expect(remedy == 2)
        #expect(remedy < settings)
        #expect(!titles.contains(AccessibilityPermission.trouble))
    }

    @Test func aMissingPermissionIsStillRemediedWhileTheAppIsSwitchedOff() {
        let titles = titles(of: filledMenu(isOn: false, isAllowed: false))

        #expect(titles.contains(AccessibilityPermission.remedy))
    }

    @Test func nothingSitsBetweenTheHeaderAndSettingsWhenAllIsWell() {
        let titles = titles(of: filledMenu(isOn: true, isAllowed: true))

        #expect(titles.firstIndex(of: "Settings…") == 2)
    }

    @Test func theDebugSectionSitsBetweenSettingsAndQuit() throws {
        let titles = titles(of: filledMenu(summary: DebugSummary()))

        let settings = try #require(titles.firstIndex(of: "Settings…"))
        let debug = try #require(titles.firstIndex(of: "Debug"))
        let quit = try #require(titles.firstIndex(of: "Quit"))

        #expect(settings < debug)
        #expect(debug < quit)
    }

    // MARK: - The debug section

    @Test func nothingDebugAppearsWithoutARecordingOrASummary() {
        let menu = filledMenu()

        #expect(!titles(of: menu).contains("Debug"))
        #expect(!titles(of: menu).contains { $0.contains("Mark This in the Recording") })
    }

    @Test func theMarkIsOfferedOnlyWhileARecordingIsRunning() {
        let scratch = URL(filePath: NSTemporaryDirectory()).appending(path: "menu-\(UUID())")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let writer = Recording.Writer(Recording(in: scratch), flushingEvery: nil)

        let off = titles(of: filledMenu(recording: writer))
        #expect(!off.contains { $0.contains("Mark This in the Recording") })

        let on = titles(of: filledMenu(recording: writer, isRecording: true))
        #expect(on.contains("Debug"))
        #expect(on.contains { $0.contains("Mark This in the Recording") })
    }

    // MARK: - Keeping its items

    /// macOS asks a delegate to update its menu again whenever anything reads it. A `Settings…`
    /// replaced between being found and being clicked takes the click to an item in no menu,
    /// silently.
    @Test func askingTwiceWithNothingChangedKeepsTheSameItems() {
        let app = AppParts()
        defer { app.remove() }
        let menu = app.statusMenu

        menu.menuNeedsUpdate(menu)
        let first = menu.items
        menu.menuNeedsUpdate(menu)

        #expect(menu.items.count == first.count)
        #expect(zip(first, menu.items).allSatisfy { $0 === $1 })
    }

    // MARK: - The menu under test

    private func filledMenu(
        recording: Recording.Writer? = nil,
        summary: DebugSummary? = nil,
        isRecording: Bool = false,
        isOn: Bool = false,
        isAllowed: Bool = true
    ) -> NSMenu {
        let app = AppParts(allowed: isAllowed, isOn: isOn, recording: recording, summary: summary)
        defer { app.remove() }
        // Switched on the way General switches it, so the store is what starts the recording.
        app.settingsStore.settings.isRecording = isRecording
        let menu = app.statusMenu
        menu.menuNeedsUpdate(menu)
        return menu
    }

    private func titles(of menu: NSMenu) -> [String] { menu.items.map(\.title) }
}
