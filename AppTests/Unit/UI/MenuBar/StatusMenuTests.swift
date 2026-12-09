import AppKit
import Foundation
import Recordings
import Testing

/// What the status menu offers, in what order, and what it does not. Written against the menu
/// `StatusMenu` fills itself, so the UI suite keeps only what needs a running app. Whether a
/// release build constructs no debug tools is decided by an `#if DEBUG` this target never runs;
/// this checks that without them nothing of them reaches the menu.
@MainActor @Suite struct StatusMenuTests {
    // MARK: - Order

    @Test func theHeaderIsFirstAndCarriesTheSwitch() {
        let menu = filledMenu()

        #expect(menu.items.first?.view is StatusMenuHeader)
        #expect(titles(of: menu).last == "Quit \(Bundle.main.name)")
    }

    /// The state line says what is wrong, and nothing repeats it.
    @Test func aMissingPermissionIsRemediedDirectlyUnderTheHeader() throws {
        let titles = titles(of: filledMenu(isOn: true, isAllowed: false))

        let remedy = try #require(titles.firstIndex(of: Permission.remedy))
        let settings = try #require(titles.firstIndex(of: "Settings…"))

        #expect(remedy == 2)
        #expect(remedy < settings)
        #expect(!titles.contains(PermissionSwitch(allowed: false).permission.trouble))
    }

    @Test func aMissingPermissionIsStillRemediedWhileTheAppIsSwitchedOff() {
        let titles = titles(of: filledMenu(isOn: false, isAllowed: false))

        #expect(titles.contains(Permission.remedy))
    }

    @Test func nothingSitsBetweenTheHeaderAndSettingsWhenAllIsWell() {
        let titles = titles(of: filledMenu(isOn: true, isAllowed: true))

        #expect(titles.firstIndex(of: "Settings…") == 2)
    }

    @Test func theDebugSectionSitsBetweenSettingsAndQuit() throws {
        let titles = titles(of: filledMenu(debugTools: debugTools()))

        let settings = try #require(titles.firstIndex(of: "Settings…"))
        let debug = try #require(titles.firstIndex(of: "Debug"))
        let quit = try #require(titles.firstIndex(of: "Quit \(Bundle.main.name)"))

        #expect(settings < debug)
        #expect(debug < quit)
    }

    /// The only place the version shows: the app has no Dock icon, so no app menu of its own.
    @Test func aboutSitsJustAboveQuit() throws {
        let titles = titles(of: filledMenu(debugTools: debugTools()))

        let about = try #require(titles.firstIndex(of: "About \(Bundle.main.name)"))

        #expect(titles[about + 1] == "Quit \(Bundle.main.name)")
        #expect(titles[about - 1].isEmpty)
    }

    // MARK: - Updates

    /// Where macOS puts it in an app menu: beside Settings.
    @Test func checkForUpdatesSitsUnderSettings() throws {
        let titles = titles(of: filledMenu())

        let settings = try #require(titles.firstIndex(of: "Settings…"))

        #expect(titles[settings + 1] == "Check for Updates…")
    }

    @Test(arguments: [true, false])
    func checkForUpdatesIsOnlyOfferedWhileACheckCanStart(canCheck: Bool) throws {
        let menu = filledMenu(canCheck: canCheck)

        let item = try #require(menu.items.first { $0.title == "Check for Updates…" })

        #expect(item.isEnabled == canCheck)
    }

    @Test func checkForUpdatesChecks() throws {
        var updater: UpdaterStandIn?
        let menu = filledMenu { updater = $0 }
        let index = try #require(menu.items.firstIndex { $0.title == "Check for Updates…" })

        menu.performActionForItem(at: index)

        #expect(updater?.checks == 1)
    }

    /// Said where it matters, under the item that would otherwise fail.
    @Test func anAppThatCannotBeReplacedSaysToMoveIt() throws {
        let menu = filledMenu(canReplaceApp: false)
        let titles = titles(of: menu)

        let check = try #require(titles.firstIndex(of: "Check for Updates…"))
        let line = menu.items[check + 1]

        #expect(line.title == "Move \(Bundle.main.name) to Applications to update it")
        #expect(!line.isEnabled)
    }

    // MARK: - The debug section

    @Test func nothingDebugAppearsWithoutTheDebugTools() {
        let menu = filledMenu()

        #expect(!titles(of: menu).contains("Debug"))
        #expect(!titles(of: menu).contains { $0.contains("Mark This in the Recording") })
    }

    @Test func theMarkIsOfferedOnlyWhileARecordingIsRunning() {
        let scratch = URL(filePath: NSTemporaryDirectory()).appending(path: "menu-\(UUID())")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let recording = Recording(in: scratch, flushingEvery: nil)

        let off = titles(of: filledMenu(debugTools: debugTools(recording: recording)))
        #expect(!off.contains { $0.contains("Mark This in the Recording") })

        let on = titles(
            of: filledMenu(debugTools: debugTools(recording: recording), isRecording: true))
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
        debugTools: DebugTools? = nil,
        isRecording: Bool = false,
        isOn: Bool = false,
        isAllowed: Bool = true,
        canCheck: Bool = true,
        canReplaceApp: Bool = true,
        updater: ((UpdaterStandIn) -> Void)? = nil
    ) -> NSMenu {
        let domains = Domains()
        domains.app.defaults.set(isRecording, forKey: "isRecording")
        let app = AppParts(domains: domains, allowed: isAllowed, isOn: isOn, debugTools: debugTools)
        defer { app.remove() }
        app.updater.canCheck = canCheck
        app.updater.canReplaceApp = canReplaceApp
        updater?(app.updater)
        let menu = app.statusMenu
        menu.menuNeedsUpdate(menu)
        return menu
    }

    private func titles(of menu: NSMenu) -> [String] { menu.items.map(\.title) }

    private func debugTools(recording: Recording? = nil) -> DebugTools {
        DebugTools(
            log: DebugLog { _ in }, recording: recording, summary: DebugSummary(),
            marker: RecordingMarker(marking: recording))
    }
}
