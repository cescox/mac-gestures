import XCTest

// XCTest, not Swift Testing: UI automation is XCTest-only.
// Only what needs a real window belongs here; each test costs a cold launch and the cursor.
// Anything a value can answer goes in a package target; drawing is graded by eye.

/// Long enough for a cold launch on a loaded machine, short enough that a broken build fails.
private let timeout: TimeInterval = 10

/// The base of every UI test: it stops at the first failure, rather than driving a window
/// already wrong through every remaining click and its timeout.
@MainActor
class UITestCase: XCTestCase {
    nonisolated override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    /// The app's name, which the build writes into this bundle too.
    static let appName = Bundle(for: UITestCase.self)
        .object(forInfoDictionaryKey: "CFBundleDisplayName") as! String
}

/// The names `Page.rowID` puts on the sidebar's rows. Spelled again here on purpose, like every
/// identifier and copy below: a test that imported them would pass after they broke.
enum RowID {
    /// Finds every row without naming them, so an unexpected row fails a test.
    static let prefix = "row."
    static func gesture(_ fingers: Int) -> String { "\(prefix)gesture.\(fingers)" }
    static let tapTuning = "\(prefix)utility.tapTuning"
    static let general = "\(prefix)utility.general"
}

enum PadControl {
    static let demo = "demoPad"
}

/// The identifier on `StatusHeader`'s switch: a menu item carrying a view has no title, so
/// this is the only handle.
enum HeaderControl {
    static let onOff = "onOff"
}

extension XCUIApplication {
    /// The app, launched with nothing remembered, and as neither launch that opens a window by
    /// itself. Keys are shadowed on the command line, never deleted: the runner's sandbox cannot
    /// write them. `refusingInputMonitoring` must go last: a leading dash reads as a key and takes
    /// the next argument as its value, so anywhere else it would swallow the next pair.
    static func launched(
        hasLaunchedBefore: Bool = true,
        refusingInputMonitoring: Bool = false
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments =
            [rememberedFrame, "", hasLaunched, hasLaunchedBefore ? "YES" : "", switchedOn, "1"]
            + (refusingInputMonitoring ? [refuseInputMonitoring] : [])
        app.launch()
        // Waited for a frame, not just existence: a status item exists before macOS places it.
        XCTAssertTrue(
            app.statusItems.firstMatch.isReady(),
            "the app launched with no status item to click"
        )
        return app
    }

    /// The window, opened the only way anyone can: through the status item. Opening it raises the
    /// policy to `.regular`, which is when the menu bar appears. Can fail when `StatusItem`
    /// rebuilds an open menu between resolving Settings… and clicking it.
    @discardableResult
    func openSettings() -> XCUIElement {
        let item = statusItems.firstMatch
        item.click()

        // Waited on for a frame, not existence: a menu lays its items out a beat after adding them,
        // and a click sent in between raises an exception.
        let settings = item.menus.firstMatch.menuItems["openSettings"]
        XCTAssertTrue(settings.isReady(), "Settings… never became clickable")
        settings.click()

        let window = windows.firstMatch
        XCTAssertTrue(window.isThere(), "Settings… opened no window")
        return window
    }

    /// The status menu's lines in order; a separator and the header read as empty. Read from the
    /// status item, since an app-wide query finds the Apple menu first. Dismissed before it
    /// answers: a tracking menu swallows the next click.
    func menuLines() -> [String] {
        let item = statusItems.firstMatch
        item.click()
        // Resolved once: indexing a query walks the hierarchy again per line.
        let lines = item.menus.firstMatch.menuItems.allElementsBoundByIndex.map(\.title)
        typeKey(.escape, modifierFlags: [])
        return lines
    }

    func stateLine() -> String? {
        Self.stateLine(in: menuLines())
    }

    /// The first line under the *Debug* heading, in a menu already read. Nil in a release build,
    /// which has no heading.
    static func stateLine(in lines: [String]) -> String? {
        guard let heading = lines.firstIndex(of: "Debug") else { return nil }
        return lines[lines.index(after: heading)...].first { !$0.isEmpty }
    }

    /// The switch in the menu's first row, only there while the menu is open. Any type, since
    /// XCUITest may surface `NSSwitch` as either role.
    var onOffSwitch: XCUIElement {
        statusItems.firstMatch.menus.firstMatch
            .descendants(matching: .any)[HeaderControl.onOff]
    }

    func clickTheHeaderSwitch() throws {
        let item = statusItems.firstMatch
        item.click()
        let control = onOffSwitch
        guard control.isThere() else {
            throw XCTSkip("the menu's first row carries no switch")
        }
        // Waited for a frame: a control in a menu item's view exists a beat before it is laid out.
        guard control.isReady() else {
            throw XCTSkip("the switch never took a frame to click")
        }
        control.click()
        typeKey(.escape, modifierFlags: [])
    }

    /// The titles of the menus `MainMenu` installed, minus the Apple menu. Not whether the bar is
    /// drawn.
    func menuBarTitles() -> [String] {
        menuBars.firstMatch.menuBarItems.allElementsBoundByIndex
            .map(\.title)
            .filter { $0 != "Apple" }
    }

    /// `NSWindow`'s key for its autosaved frame. The leading dash puts it in the argument domain.
    private static var rememberedFrame: String { "-NSWindow Frame Window" }

    /// The marker `FirstLaunch` reads, spelled here since a UI test links against nothing in the
    /// app.
    private static var hasLaunched: String { "-hasLaunched" }

    /// What a debug build reads to answer every permission question with no. Read off
    /// `CommandLine`, not a defaults key.
    private static var refuseInputMonitoring: String { "--refuse-input-monitoring" }

    /// `SettingsStore`'s key for the on/off switch. Passed as `1`, never `YES`: the argument domain
    /// keeps `YES` as a string, which the store's `as? Bool` ignores.
    private static var switchedOn: String { "-isOn" }
}

extension XCUIElement {
    /// Whether it is here, waiting only if not yet: `waitForExistence` alone costs a second even
    /// when the element is already there.
    func isThere(within timeout: TimeInterval = timeout) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    /// Whether it can be clicked, waiting only if not yet: a view-drawn element joins the hierarchy
    /// before it has a frame.
    func isReady(within timeout: TimeInterval = timeout) -> Bool {
        if isHittable { return true }
        let hittable = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "isHittable == true"), object: self)
        return XCTWaiter().wait(for: [hittable], timeout: timeout) == .completed
    }
}

extension XCUIElement {
    var closeButton: XCUIElement { buttons["_XCUI:CloseWindow"] }
}

/// The window's sidebar: one list, the gestures grouped above the utilities.
extension XCUIElement {
    /// The split view's first item. Not the row list inside, which overdraws a point at each edge.
    var sidebar: XCUIElement {
        splitGroups.firstMatch.children(matching: .group).element(boundBy: 0)
    }

    /// The rows in drawn order, each one combined accessibility element, found by identifier
    /// prefix. That skips the empty rows a `Section` adds.
    var rows: [XCUIElement] {
        outlines.firstMatch.rowElements.allElementsBoundByIndex
    }

    var rowIDs: [String] {
        rows.map(\.identifier)
    }

    /// What a screen reader reads for each row: a combined element's value, since its label is
    /// empty.
    var rowAnnouncements: [String] {
        rows.map { $0.value as? String ?? "" }
    }

    /// The selected row's identifier, read through its cell, which alone carries `Selected`.
    var selectedRowID: String? {
        outlines.firstMatch.cells.allElementsBoundByIndex
            .first(where: \.isSelected)?
            .rowElements.firstMatch.identifier
    }

    private var rowElements: XCUIElementQuery {
        descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", RowID.prefix))
    }

    /// The row for one page, by identifier. The element inside the `OutlineRow`, which reports
    /// itself disabled, and XCUITest refuses to click a disabled element.
    /// Waited on for a frame: right after `openSettings()` the outline exists before its rows are
    /// laid out.
    func row(forPage id: String) -> XCUIElement {
        let row = outlines.firstMatch.descendants(matching: .any)[id]
        XCTAssertTrue(row.isReady(), "the row for \(id) never became clickable")
        return row
    }
}
