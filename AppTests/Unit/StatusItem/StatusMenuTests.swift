import AppKit
import Clocks
import Foundation
import Recordings
import Testing

/// What the status menu offers, in what order, and what it does not. Written against the menu
/// `StatusItem` fills, so the UI suite keeps only what needs a running app. A release build's
/// missing debug tools are decided outside this target; this checks nil ones add nothing.
@MainActor @Suite struct StatusMenuTests {
    // MARK: - Order

    /// The header alone says whether the app is watching, so it goes first; the rest are commands.
    @Test func theHeaderIsFirstAndCarriesTheSwitch() {
        let menu = menuOfStatusItem()

        #expect(menu.items.first?.view is StatusHeader)
        #expect(titles(of: menu).last == "Quit")
    }

    @Test func aDenialIsReadDirectlyUnderTheHeader() throws {
        let titles = titles(of: menuOfStatusItem(isOn: true, isGranted: false))

        let denial = try #require(titles.firstIndex(of: InputMonitoring.Denial.notAllowed.words))
        let remedy = try #require(titles.firstIndex(of: InputMonitoring.remedy))
        let settings = try #require(titles.firstIndex(of: "Settings…"))

        // Index 1 is the separator under the header, so the denial is the first thing after it.
        #expect(denial == 2)
        #expect(remedy < settings)
    }

    @Test func aDenialIsStillExplainedWhileTheAppIsSwitchedOff() throws {
        let titles = titles(of: menuOfStatusItem(isOn: false, isGranted: false))

        #expect(titles.contains(InputMonitoring.Denial.notAllowed.words))
        #expect(titles.contains(InputMonitoring.remedy))
        #expect(!titles.contains(try #require(InputMonitoring.Denial.notAllowed.detail)))
    }

    @Test func nothingSitsBetweenTheHeaderAndSettingsWhenAllIsWell() {
        let titles = titles(of: menuOfStatusItem(isOn: true, isGranted: true))

        #expect(titles.firstIndex(of: "Settings…") == 2)
    }

    @Test func theDebugSectionSitsBetweenSettingsAndQuit() throws {
        let titles = titles(of: menuOfStatusItem(summary: DebugSummary()))

        let settings = try #require(titles.firstIndex(of: "Settings…"))
        let debug = try #require(titles.firstIndex(of: "Debug"))
        let quit = try #require(titles.firstIndex(of: "Quit"))

        #expect(settings < debug)
        #expect(debug < quit)
    }

    // MARK: - The debug section

    @Test func nothingDebugAppearsWithoutARecordingOrAReadout() {
        let menu = menuOfStatusItem()

        #expect(!titles(of: menu).contains("Debug"))
        #expect(!titles(of: menu).contains { $0.contains("Mark This in the Recording") })
    }

    @Test func theMarkIsOfferedOnlyWhileARecordingIsRunning() {
        let scratch = URL(filePath: NSTemporaryDirectory()).appending(path: "menu-\(UUID())")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let writer = Recording.Writer(Recording(in: scratch), flushingEvery: nil)

        let off = titles(of: menuOfStatusItem(recording: writer))
        #expect(!off.contains { $0.contains("Mark This in the Recording") })

        writer.isOn = true
        let on = titles(of: menuOfStatusItem(recording: writer))
        #expect(on.contains("Debug"))
        #expect(on.contains { $0.contains("Mark This in the Recording") })
    }

    // MARK: - Keeping its items

    /// macOS asks a delegate to update its menu again whenever anything reads it. A `Settings…`
    /// replaced between being found and being clicked takes the click to an item in no menu,
    /// silently.
    @Test func askingTwiceWithNothingChangedKeepsTheSameItems() {
        let item = statusItem()
        let menu = NSMenu()

        item.menuNeedsUpdate(menu)
        let first = menu.items
        item.menuNeedsUpdate(menu)

        #expect(menu.items.count == first.count)
        #expect(zip(first, menu.items).allSatisfy { $0 === $1 })
    }

    // MARK: - The menu under test

    private func menuOfStatusItem(
        recording: Recording.Writer? = nil,
        summary: DebugSummary? = nil,
        isOn: Bool = false,
        isGranted: Bool = true
    ) -> NSMenu {
        let menu = NSMenu()
        statusItem(recording: recording, summary: summary, isOn: isOn, isGranted: isGranted)
            .menuNeedsUpdate(menu)
        return menu
    }

    private func statusItem(
        recording: Recording.Writer? = nil,
        summary: DebugSummary? = nil,
        isOn: Bool = false,
        isGranted: Bool = true
    ) -> StatusItem {
        StatusItem(
            listening: Listening(start: { true }, stop: {}, clock: Clock(), isOn: isOn),
            inputMonitoring: InputMonitoring(
                isGranted: isGranted, ask: { isGranted }, clock: Clock(), granted: {}
            ),
            settingsStore: SettingsStore(
                defaults: UserDefaults(suiteName: "menu-\(UUID().uuidString)")!,
                loaded: Settings(), pushThresholds: { _ in }, pushOn: { _ in },
                pushLogging: { _ in }, pushRecording: { _ in }
            ),
            recording: recording,
            summary: summary,
            showSettings: {},
            allowInputMonitoring: {}
        )
    }

    private func titles(of menu: NSMenu) -> [String] { menu.items.map(\.title) }
}
