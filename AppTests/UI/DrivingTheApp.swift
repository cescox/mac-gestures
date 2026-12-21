import AppKit
import XCTest

// XCTest, not Swift Testing: UI automation is XCTest-only.
// Only what needs a real window belongs here; each test costs a cold launch and the cursor.
// A debug build hides what it has stored, for reads only: what a run writes still lands in real
// preferences. Values are passed as property lists: a bare `-isOn 1` arrives as a string.

/// Long enough for a cold launch on a loaded machine, short enough that a broken build fails
/// rather than hangs.
private let timeout: TimeInterval = 10

/// The build the suite drives, which `scripts/test.sh` names: the suite builds no app of its own,
/// so a run tests exactly the bundle it was handed.
private let appUnderTest: URL = {
    guard let path = ProcessInfo.processInfo.environment["APP_UNDER_TEST"] else {
        fatalError("no app to drive: run the suite with ./scripts/test.sh --ui")
    }
    return URL(fileURLWithPath: path)
}()

/// The base of every UI test: it stops at the first failure, rather than driving a window
/// already wrong through every remaining click and its timeout.
@MainActor
class UITestCase: XCTestCase {
    nonisolated override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    static let appIdentifier = String((Bundle(for: UITestCase.self).bundleIdentifier ?? "").dropLast(".uitests".count))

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
    static let tuning = "\(prefix)utility.tuning"
    static let general = "\(prefix)utility.general"
}

// The copy a test reads or presses, one enum per place. Finding an element by its copy checks
// the copy too.

enum OnboardingCopy {
    /// What its window is found by, rather than by a title that changes with the step.
    static let window = "onboarding"
    static let getStarted = "Get Started"
    static let openSystemSettings = "Open System Settings"
    static let firstGestureTitle = "Try a gesture"
    /// What the first-gesture step's pop-up is called for VoiceOver.
    static let action = "Action"
    static let notNow = "Not Now"
    /// The last step's heading while macOS has not allowed the app to see the trackpad.
    static let finishTitle = "One thing left"
    static let chooseActions = "Choose Actions"
}

/// What the app says while macOS does not let it see the trackpad.
enum PermissionCopy {
    @MainActor static let trouble = "\(UITestCase.appName) can't see your trackpad"
    static let remedy = "Allow Access…"
    @MainActor static let spokenStatusItem = "\(UITestCase.appName), Not seeing your trackpad"
}

enum StatusMenuCopy {
    static let settings = "Settings…"
    @MainActor static let quit = "Quit \(UITestCase.appName)"
}

enum ActionCopy {
    static let middleClick = "Middle Click"
}

/// The status menu's debug heading and its line while the app is off. Never localised.
enum DebugSummaryCopy {
    static let heading = "Debug"
    static let off = "Off"
}

enum GestureRowCopy {
    static let usedByMacOS = "Used by macOS"
    static let usedByMiddleDrag = "Used by Middle Drag"
    static let middleDrag = "Middle Drag"
    static let noAction = "Add Action"
    /// In the row's secondary-click menu, and the dialog that item opens.
    static let removeAction = "Remove Action…"
    static let removeOneTap = "Remove the action from 1 Tap with Three Fingers?"
    static let cancel = "Cancel"
}

enum SystemGestureSheetCopy {
    static let tapsTitle = "macOS is using three-finger taps"
    static let swipeTitle = "macOS is using this swipe"
    static let fourFingerSwipesTitle = "macOS is using four-finger swipes"
    static let notNow = "Not Now"
    static let openTrackpadSettings = "Open Trackpad Settings…"
    static let zoomsWithOption = "macOS zooms the screen while you hold ⌥"
    static let openZoomSettings = "Open Zoom Settings…"
}

enum MiddleDragSheetCopy {
    static let title = "Middle Drag is using this swipe"
    static let turnOff = "Turn Off Middle Drag"
}

enum MappingSheetCopy {
    static let keyCombination = "Key Combination…"
    static let cancel = "Cancel"
    static let removeAction = "Remove Action"
    /// Under the form once Remove Action is pressed: nothing is removed yet.
    static let doneRemoves = "Done removes the action from this gesture."
}

/// Tuning's readout before anything is tried.
enum ReadoutCopy {
    static let invitation = "Tap, swipe or click to try it out"
}

/// The strip across the top of every page while the app is switched off.
enum StatusBannerCopy {
    @MainActor static let switchedOff =
        "\(UITestCase.appName) is off. No action runs until you turn it on."
}

enum PadControl {
    static let demo = "demoPad"
}

/// The identifier on the app's on/off switch, in the titlebar and the status menu: a menu item
/// carrying a view has no title, and a page has switches of its own.
enum OnOffControl {
    static let identifier = "onOff"
}

/// The status menu's items, named for the selector each sends.
enum StatusMenuControl {
    static let settings = "openSettings"
}

/// The keys System Settings writes for the trackpad's gesture options. Passed on every launch,
/// at zero unless asked: the argument domain overrides every `UserDefaults` domain, so the
/// machine's own settings never leak into a test.
enum TrackpadKey: String, CaseIterable {
    /// *Look up & data detectors*; 2 is *Tap with Three Fingers*.
    case threeFingerTap = "TrackpadThreeFingerTapGesture"
    /// *Swipe between pages* at 1, *Swipe between full-screen applications* on three fingers at 2.
    case threeFingerHorizontal = "TrackpadThreeFingerHorizSwipeGesture"
    /// *Swipe between full-screen applications* on four fingers; 2 is on.
    case fourFingerHorizontal = "TrackpadFourFingerHorizSwipeGesture"
    /// *Mission Control* and *App Exposé* on three fingers; 2 is on.
    case threeFingerVertical = "TrackpadThreeFingerVertSwipeGesture"
    /// *Mission Control* and *App Exposé* on four fingers; 2 is on.
    case fourFingerVertical = "TrackpadFourFingerVertSwipeGesture"

    static let on = 2

    /// *Three Finger Drag*, a bool, so not a case. Always passed off: on, it takes the three-finger
    /// click and swipes.
    static let threeFingerDrag = "TrackpadThreeFingerDrag"
}

/// The keys `BoundActions` stores a gesture's action under. Middle click is the action a test
/// binds, since it needs nothing more. Read only: a binding passed this way is never written.
enum BoundKey: String {
    case threeFingerTap = "action.global.3F.tap.1"
    /// Middle Drag on the Three Fingers page.
    case threeFingerMove = "action.global.3F.move"
}

/// The Dock's switch for each vertical option, passed off unless asked, like `TrackpadKey`.
enum DockKey: String, CaseIterable {
    case missionControl = "showMissionControlGestureEnabled"
    case appExpose = "showAppExposeGestureEnabled"
}

extension XCUIApplication {
    /// The app, launched clean, and by default neither owing onboarding nor refused access, and
    /// with automatic updates answered off: each opens onboarding uninvited.
    static func launched(
        hasFinishedOnboarding: Bool = true,
        hasAnsweredUpdates: Bool = true,
        switchedOn: Bool = true,
        refusingAccessibility: Bool = false,
        trackpad: [TrackpadKey: Int] = [:],
        dock: [DockKey: Bool] = [:],
        middleClickOn bound: [BoundKey] = [],
        zoomingWith modifiers: Int? = nil
    ) -> XCUIApplication {
        let app = XCUIApplication(url: appUnderTest)
        app.launchEnvironment[cleanLaunch] = "1"
        if refusingAccessibility { app.launchEnvironment[refuseAccessibility] = "1" }
        app.launchArguments = [
            Self.hasFinishedOnboarding, plist(hasFinishedOnboarding), isOn, plist(switchedOn),
        ]
        for key in TrackpadKey.allCases {
            app.launchArguments += ["-\(key.rawValue)", plist(trackpad[key] ?? 0)]
        }
        app.launchArguments += ["-\(TrackpadKey.threeFingerDrag)", plist(false)]
        // Accessibility Zoom's scroll gesture, off unless asked for: on, Middle Drag's row grows a
        // warning.
        app.launchArguments += ["-closeViewScrollWheelToggle", plist(modifiers != nil)]
        if let modifiers {
            app.launchArguments += ["-closeViewScrollWheelModifiersInt", plist(modifiers)]
        }
        for key in DockKey.allCases {
            app.launchArguments += ["-\(key.rawValue)", plist(dock[key] ?? false)]
        }
        if hasAnsweredUpdates {
            app.launchArguments += [answeredUpdates, plist(false)]
        }
        for key in bound {
            app.launchArguments += ["-\(key.rawValue)", "<dict><key>kind</key><string>middleClick</string></dict>"]
        }
        // Keyboard navigation on whatever the machine says: off, Tab skips buttons and rows.
        app.launchArguments += ["-AppleKeyboardUIMode", "3"]
        app.launch()
        // Waited for a frame, not just existence: a status item exists before macOS places it.
        XCTAssertTrue(
            app.statusItems.firstMatch.isReady(),
            "the app launched with no status item to click"
        )
        return app
    }

    /// The window, opened by opening the running app again. Not by clicking the status menu: a
    /// click sent before the menu is laid out can land on another app's window.
    @discardableResult
    func openTheWindow() -> XCUIElement {
        guard let running = NSRunningApplication.runningApplications(withBundleIdentifier: UITestCase.appIdentifier).first,
              let url = running.bundleURL
        else {
            XCTFail("the app is not running, so there is nothing to open again")
            return windows.firstMatch
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())

        let window = windows.firstMatch
        XCTAssertTrue(window.isThere(), "opening the app again showed no window")
        return window
    }

    /// The window, opened through the status menu's *Settings…*. Only for testing that item; see
    /// `openTheWindow`.
    @discardableResult
    func openTheWindowFromTheStatusMenu() -> XCUIElement {
        chooseInTheStatusMenu(StatusMenuControl.settings)
        let window = windows.firstMatch
        XCTAssertTrue(window.isThere(), "Settings… opened no window")
        return window
    }

    /// Clicks the status menu's item `id`, one of `StatusMenuControl`.
    func chooseInTheStatusMenu(_ id: String) {
        let item = statusItems.firstMatch
        let choice = item.menus.firstMatch.menuItems[id]
        // Clicked again if the menu closed at once: a click released late reads to the menu as a
        // press held and let go, which closes it, and a CI runner can synthesize one that slowly.
        let opened = (1...3).contains { _ in
            item.click()
            return choice.isReady(within: 3)
        }
        XCTAssertTrue(opened, "the status menu's \(id) never became clickable")
        choice.click()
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
        guard let heading = lines.firstIndex(of: DebugSummaryCopy.heading) else { return nil }
        return lines[lines.index(after: heading)...].first { !$0.isEmpty }
    }

    /// The switch in the menu's first row, only there while the menu is open. Any type, since
    /// XCUITest may surface `NSSwitch` as either role.
    var onOffSwitch: XCUIElement {
        statusItems.firstMatch.menus.firstMatch
            .descendants(matching: .any)[OnOffControl.identifier]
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

    /// A bool the argument domain hands back as a bool, not a string.
    private static func plist(_ yes: Bool) -> String { yes ? "<true/>" : "<false/>" }

    /// A number the argument domain hands back as a number.
    private static func plist(_ number: Int) -> String { "<integer>\(number)</integer>" }

    /// The marker `Onboarding` reads.
    private static var hasFinishedOnboarding: String { "-hasFinishedOnboarding" }

    /// `SettingsStore`'s key for the on/off switch.
    private static var isOn: String { "-isOn" }

    /// Where the updater keeps the answer about automatic updates. A debug build never starts it.
    private static var answeredUpdates: String { "-SUEnableAutomaticChecks" }

    /// The environment variable that starts a debug build from no stored preference.
    private static var cleanLaunch: String { "CLEAN_LAUNCH" }

    /// The environment variable that makes a debug build answer every permission check with no.
    private static var refuseAccessibility: String { "REFUSE_ACCESSIBILITY" }
}

extension XCUIElement {
    /// Whether it is here, waiting only if not yet: `waitForExistence` alone costs a second even
    /// when the element is already there.
    func isThere(within timeout: TimeInterval = timeout) -> Bool {
        exists || waitForExistence(timeout: timeout)
    }

    /// Whether it has gone, waiting only if not yet. Not `!isThere`: a sheet leaves over an
    /// animation, and a slow Mac is still drawing it when the click returns.
    func isGone(within timeout: TimeInterval = timeout) -> Bool {
        !exists || waitForNonExistence(timeout: timeout)
    }

    /// Whether it can be clicked, waiting only if not yet. Hittable is not enough: an element off
    /// screen can be hittable with an empty frame, and a click there lands on something else.
    func isReady(within timeout: TimeInterval = timeout) -> Bool {
        let placed = { self.isHittable && !self.frame.isEmpty }
        if placed() { return true }
        let ready = XCTNSPredicateExpectation(
            predicate: NSPredicate { _, _ in placed() }, object: nil)
        return XCTWaiter().wait(for: [ready], timeout: timeout) == .completed
    }
}

extension UITestCase {
    /// Waits for `pad` to say it is performing `announcement`: the pad follows the pointer a run
    /// loop turn later.
    func expect(_ pad: XCUIElement, toRead announcement: String) {
        let reads = expectation(
            for: NSPredicate(format: "label == %@", announcement), evaluatedWith: pad)
        wait(for: [reads], timeout: 5)
    }
}

extension XCUIElement {
    var closeButton: XCUIElement { buttons["_XCUI:CloseWindow"] }

    /// The first text reading `text`. By label or value: SwiftUI puts a text in its label, AppKit
    /// in its value.
    func text(reading text: String) -> XCUIElement {
        staticTexts.matching(NSPredicate(format: "label == %@ OR value == %@", text, text)).firstMatch
    }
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
    var spokenRows: [String] {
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

    /// The row for one page, by identifier: the element inside, not the `OutlineRow` around it,
    /// which reports itself disabled, and XCUITest refuses to click a disabled element.
    func row(forPage id: String) -> XCUIElement {
        let row = outlines.firstMatch.descendants(matching: .any)[id]
        XCTAssertTrue(row.isReady(), "the row for \(id) never became clickable")
        return row
    }
}

/// A gesture page's rows, which scroll under the pinned pad.
extension XCUIElement {
    var pad: XCUIElement { descendants(matching: .any)[PadControl.demo] }

    func hoverTheRow(reading text: String) {
        scrollToTheRow(reading: text).hover()
    }

    /// Scrolls the row carrying `text` wholly into the form's frame. Both directions are tried,
    /// since natural scrolling decides which way a step goes. Checked by frame, not `isHittable`:
    /// the accessibility tree does not clip, so a row under the pad is still hittable.
    @discardableResult
    func scrollToTheRow(reading text: String) -> XCUIElement {
        let row = theRow(reading: text)
        XCTAssertTrue(row.isThere(), "no row reads \(text)")
        let form = scrollingForm(holding: row)
        let middle = form.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        for step in [-40, 40] as [CGFloat] {
            for _ in 0..<12 where !form.frame.contains(row.frame) {
                middle.scroll(byDeltaX: 0, deltaY: step)
            }
        }
        XCTAssertTrue(form.frame.contains(row.frame), "the row reading \(text) could not be scrolled onto the screen")
        // Off the rows: a help tag left showing is a window an audit reports.
        pad.hover()
        return row
    }

    private func theRow(reading text: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label == %@", text)).element(boundBy: 0)
    }

    /// Whether `element` is partly out of its scrolling form's frame. False outside one.
    func isScrolledOff(_ element: XCUIElement) -> Bool {
        let form = scrollingForm(holding: element)
        return form.exists && !form.frame.contains(element.frame)
    }

    /// The scrolling form `element` is in, found by its label, or by its value where a static
    /// text leaves the label empty.
    private func scrollingForm(holding element: XCUIElement) -> XCUIElement {
        let reads = element.label.isEmpty ? (element.value as? String) ?? "" : element.label
        return scrollViews.containing(.any, identifier: reads).firstMatch
    }
}
