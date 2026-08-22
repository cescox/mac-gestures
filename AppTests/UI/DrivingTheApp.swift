import XCTest

// Stays on XCTest: `XCUIApplication` drives a second process through the test manager.
// Only what needs a real window belongs here: each test costs a cold launch and the cursor.
// Anything a value can answer goes in a package target; drawing is read off screenshots.

/// Long enough for a cold launch on a loaded machine, short enough that a broken build fails.
private let timeout: TimeInterval = 10

/// What every UI test class here inherits. It stops at the first failure, since a window already
/// wrong would otherwise be driven through every remaining click, each waiting out the timeout.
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

/// The identifiers `Sidebar` puts on a row's two texts, spelled here because a UI test links
/// against nothing in the app. Change both sides together.
enum RowText {
    static let title = "rowTitle"
    static let detail = "rowDetail"
}

extension XCUIApplication {
    /// The app, launched with nothing remembered about its window. The stored frame is shadowed,
    /// not deleted: the runner's sandbox cannot write another app's preferences.
    static func launched() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [rememberedFrame, ""]
        app.launch()
        // Waited for here so no test has to: an accessory app shows nothing else to ask a question
        // of.
        XCTAssertTrue(
            app.statusItems.firstMatch.isThere(),
            "the app launched without a status item"
        )
        return app
    }

    /// The window, opened the only way anyone can: through the status item. Opening it raises the
    /// policy to `.regular`, which is when the menu bar appears. Read through the status item's own
    /// menu, since an app-wide query walks the menu bar first.
    @discardableResult
    func openSettings() -> XCUIElement {
        let item = statusItems.firstMatch
        item.click()
        item.menus.firstMatch.menuItems["openSettings"].click()

        let window = windows.firstMatch
        XCTAssertTrue(window.isThere(), "Settings… opened no window")
        return window
    }

    /// The status menu's lines in order; a separator reads as empty. Read from the status item,
    /// since an app-wide query finds the Apple menu first. Dismissed before it answers: a tracking
    /// menu swallows the next click.
    func menuLines() -> [String] {
        let item = statusItems.firstMatch
        item.click()
        // Resolved once: indexing a query walks the hierarchy again per line.
        let lines = item.menus.firstMatch.menuItems.allElementsBoundByIndex.map(\.title)
        typeKey(.escape, modifierFlags: [])
        return lines
    }

    /// What the menu says the app is doing: the first line under Settings…. Found that way, not
    /// counted to, since the lines below it vary with the trackpads.
    func stateLine() -> String? {
        menuLines().dropFirst().first { !$0.isEmpty }
    }

    /// The titles of the menus `MainMenu` installed, minus the Apple menu. Not whether the bar is
    /// drawn: `install()` runs at launch, so they are in the hierarchy either way.
    func menuBarTitles() -> [String] {
        menuBars.firstMatch.menuBarItems.allElementsBoundByIndex
            .map(\.title)
            .filter { $0 != "Apple" }
    }

    /// `NSWindow`'s key for its autosaved frame. The leading dash puts it in the argument domain.
    private static var rememberedFrame: String { "-NSWindow Frame Window" }
}

extension XCUIElement {
    /// Whether it is here, waiting only if not yet: `waitForExistence` alone costs a second even
    /// when the element is already there.
    func isThere(within timeout: TimeInterval = timeout) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }
}

/// The window's sidebar: one list, the gestures grouped above the utilities.
extension XCUIElement {
    /// The split view's first item. Not the row list inside, which overdraws a point at each edge.
    var sidebar: XCUIElement {
        splitGroups.firstMatch.children(matching: .group).element(boundBy: 0)
    }

    /// The rows that are rows. Filtered by title: two `Section`s put text-less rows in the outline,
    /// and asking one of those fails the query.
    var rows: XCUIElementQuery {
        outlines.firstMatch.children(matching: .outlineRow)
            .containing(.staticText, identifier: RowText.title)
    }

    /// The rows, resolved once: per-index queries resolve the whole list each time.
    var allRows: [XCUIElement] {
        rows.allElementsBoundByIndex
    }

    var rowTitles: [String] {
        allRows.map(\.rowTitle)
    }

    var selectedRow: String? {
        allRows.first(where: \.isSelected)?.rowTitle
    }

    /// A row's title is its value, not its label, which is empty for a `Text` inside a row.
    var rowTitle: String {
        staticTexts[RowText.title].value as? String ?? ""
    }

    /// Empty for a utility row, which carries no second line.
    var rowDetail: String {
        let detail = staticTexts[RowText.detail]
        return detail.exists ? detail.value as? String ?? "" : ""
    }
}
