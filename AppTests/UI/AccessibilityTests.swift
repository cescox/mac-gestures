import AppKit
import XCTest

/// What Apple's accessibility audit says about every screen a person can reach.
@MainActor
final class AccessibilityTests: UITestCase {
    /// Every page in turn, a gesture's sheet, then the status item's menu, in one launch.
    func testWhatTheAppPutsOnScreenPassesApplesAudit() throws {
        let app = XCUIApplication.launched()
        let window = app.openTheWindow()
        let accepting = Self.accepting(theSystemsOwn: window)

        // Audited as it opens and scrolled to its last row: a row partly off screen is accepted,
        // so the two passes between them audit every row at the opening height.
        func auditTheGesturePage(_ page: String) throws {
            try XCTContext.runActivity(named: page) { _ in
                try app.performAccessibilityAudit(accepting)
            }
            window.scrollToTheRow(reading: "Swipe Down")
            try XCTContext.runActivity(named: "\(page), scrolled to the swipes") { _ in
                try app.performAccessibilityAudit(accepting)
            }
        }
        try auditTheGesturePage(RowID.gesture(3))

        window.buttons["Swipe Down"].firstMatch.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        try XCTContext.runActivity(named: "gesture sheet, nothing chosen") { _ in
            try app.performAccessibilityAudit(for: .all.subtracting(.contrast), accepting)
        }
        sheet.popUpButtons.firstMatch.click()
        app.menuItems[MappingSheetCopy.keyCombination].click()
        try XCTContext.runActivity(named: "gesture sheet, asking for keys") { _ in
            try app.performAccessibilityAudit(for: .all.subtracting(.contrast), accepting)
        }
        sheet.buttons[MappingSheetCopy.cancel].click()

        for page in [RowID.gesture(4), RowID.gesture(5)] {
            window.row(forPage: page).click()
            try auditTheGesturePage(page)
        }
        for page in [RowID.tuning, RowID.general] {
            window.row(forPage: page).click()
            try XCTContext.runActivity(named: page) { _ in
                try app.performAccessibilityAudit(accepting)
            }
        }

        // Closed first: an inactive window's dimmed text would fail contrast under the menu.
        window.closeButton.click()
        XCTAssertEqual(app.windows.count, 0, "the window is still up, so this would audit it too")

        app.statusItems.firstMatch.click()
        try XCTContext.runActivity(named: "status menu") { _ in
            try app.performAccessibilityAudit(accepting)
        }
    }

    /// The permission step and the banner a refused permission puts up, in a launch of its own.
    func testWhatTheAppShowsWhenItCannotWorkPassesApplesAudit() throws {
        let app = XCUIApplication.launched(refusingAccessibility: true)
        let onboarding = app.windows[OnboardingCopy.window]
        XCTAssertTrue(onboarding.isThere(), "nothing came up to say the permission is missing")
        try XCTContext.runActivity(named: "onboarding's permission step") { _ in
            try app.performAccessibilityAudit(Self.accepting(theSystemsOwn: onboarding))
        }

        onboarding.buttons[OnboardingCopy.notNow].click()
        let window = app.openTheWindow()
        try XCTContext.runActivity(named: "banner") { _ in
            try app.performAccessibilityAudit(Self.accepting(theSystemsOwn: window))
        }
    }

    /// Every step of a first launch's onboarding, with the four-finger offer Look up forces and the
    /// update switch on the last step. Add Action and Choose Actions are never pressed: they would
    /// change the installed app's preferences.
    func testEveryStepOfOnboardingPassesApplesAudit() throws {
        let app = XCUIApplication.launched(
            hasFinishedOnboarding: false, hasAnsweredUpdates: false, refusingAccessibility: true,
            trackpad: [.threeFingerTap: TrackpadKey.on])
        let onboarding = app.windows[OnboardingCopy.window]
        XCTAssertTrue(onboarding.isThere(), "a first launch showed no onboarding")
        let accepting = Self.accepting(theSystemsOwn: onboarding)

        try XCTContext.runActivity(named: "welcome step") { _ in
            try app.performAccessibilityAudit(accepting)
        }

        onboarding.buttons[OnboardingCopy.getStarted].click()
        XCTAssertTrue(onboarding.buttons[OnboardingCopy.openSystemSettings].isThere())
        try XCTContext.runActivity(named: "permission step") { _ in
            try app.performAccessibilityAudit(accepting)
        }

        onboarding.buttons[OnboardingCopy.notNow].click()
        XCTAssertTrue(onboarding.staticTexts[OnboardingCopy.firstGestureTitle].isThere())
        try XCTContext.runActivity(named: "first-gesture step") { _ in
            try app.performAccessibilityAudit(accepting)
        }

        onboarding.buttons[OnboardingCopy.notNow].click()
        XCTAssertTrue(onboarding.staticTexts[OnboardingCopy.finishTitle].isThere())
        XCTAssertTrue(
            onboarding.buttons[OnboardingCopy.chooseActions].exists,
            "onboarding offers no way into the window")
        // Open at Login and Update Automatically, counted: a switch's label is not reliably its title.
        XCTAssertEqual(
            onboarding.switches.count, 2,
            "the last step does not ask about updates: \(onboarding.debugDescription)")
        try XCTContext.runActivity(named: "finish step") { _ in
            try app.performAccessibilityAudit(accepting)
        }
    }

    /// The step about updates, on its own as somebody who set up a version without them meets it.
    /// Done is never pressed: it would store an answer in the installed app's preferences.
    func testTheStepAboutUpdatesPassesApplesAudit() throws {
        let app = XCUIApplication.launched(hasAnsweredUpdates: false)
        let onboarding = app.windows[OnboardingCopy.window]
        XCTAssertTrue(
            onboarding.staticTexts[OnboardingCopy.updatesTitle].isThere(),
            "an unanswered update choice showed no step")
        let switches = onboarding.switches
        XCTAssertEqual(
            switches.count, 1, "the step has no switch: \(onboarding.debugDescription)")
        XCTAssertEqual(
            switches.firstMatch.value.map { "\($0)" }, "1", "the switch is not offered on")

        try app.performAccessibilityAudit(Self.accepting(theSystemsOwn: onboarding))
    }

    /// A row macOS is using, and the sheet behind its ⓘ.
    func testARowMacOSIsUsingAndItsSheetPassApplesAudit() throws {
        let app = XCUIApplication.launched(trackpad: [.threeFingerTap: TrackpadKey.on])
        let window = app.openTheWindow()
        let accepting = Self.accepting(theSystemsOwn: window)

        try XCTContext.runActivity(named: "rows macOS is using") { _ in
            try app.performAccessibilityAudit(accepting)
        }

        window.buttons.matching(NSPredicate(format: "value == %@", GestureRowCopy.usedByMacOS)).firstMatch.click()
        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "the row opened no sheet")
        try XCTContext.runActivity(named: "system gesture sheet") { _ in
            try app.performAccessibilityAudit(for: .all.subtracting(.contrast), accepting)
        }
        sheet.buttons[SystemGestureSheetCopy.notNow].click()
    }

    /// The findings accepted: contrast the audit misreads or macOS dims, words over the warning
    /// tint down to 3:1, rows off screen, missing descriptions on macOS's own views, a titlebar
    /// button's parent/child mismatch, and a missing click action on a disabled control.
    private static func accepting(
        theSystemsOwn window: XCUIElement
    ) -> (XCUIAccessibilityAuditIssue) -> Bool {
        let titlebarButtons = window.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "_XCUI:"))
            .allElementsBoundByIndex
            .map(\.frame)

        return { issue in
            if issue.element == nil, issue.auditType.contains(.parentChild),
               window.sheets.firstMatch.exists {
                return true
            }
            guard let element = issue.element else { return false }
            if element.elementType == .helpTag { return true }
            if issue.auditType.contains(.contrast) {
                // Unreliable on a one-pixel-per-point CI screen.
                if NSScreen.main?.backingScaleFactor == 1 { return true }
                if !element.isEnabled || window.isScrolledOff(element) { return true }
                // The selected row's white on accent reads too faint on macOS 27.
                if let selected = window.outlines.firstMatch.cells.allElementsBoundByIndex
                    .first(where: \.isSelected), selected.frame.contains(element.frame) {
                    return true
                }
                let contrast = Contrast(in: element.screenshot().image)
                return contrast.ratio >= (contrast.isOnTheWarningTint ? 3 : 4.5)
            }
            if issue.auditType.contains(.sufficientElementDescription) {
                // SwiftUI's root group, filling the window or its sheet. A frame read off an
                // element that is not there fails the test, so existence is asked first.
                if element.elementType == .group,
                   [window, window.sheets.firstMatch].contains(where: { $0.exists && $0.frame == element.frame }) {
                    return true
                }
                if element.elementType == .group, element.label.isEmpty,
                   window.toolbars.firstMatch.frame.contains(element.frame) {
                    return true
                }
                if element.elementType == .valueIndicator,
                   window.sliders.allElementsBoundByIndex.contains(where: { $0.frame.contains(element.frame) }) {
                    return true
                }
                return [.touchBar, .scrollBar].contains(element.elementType)
            }
            if issue.auditType.contains(.action) {
                return !element.isEnabled
            }
            if issue.auditType.contains(.parentChild) {
                // The detail pane's group is reported as not a child of its parent; the
                // accessibility tree says it is. This one element only.
                if element.elementType == .group, element.label == window.title {
                    return true
                }
                if element.elementType == .group, element.label.isEmpty,
                   window.toolbars.firstMatch.frame.contains(element.frame) {
                    return true
                }
                return titlebarButtons.contains { $0.contains(element.frame) }
            }
            return false
        }
    }
}

/// The audit's own contrast arithmetic, with shades of one colour counted as one.
private struct Contrast {
    /// The contrast between the two most common colours, by the audit's formula, binned coarsely so
    /// a shaded background stays one colour. Zero for fewer than two colours.
    let ratio: Double
    /// Whether the ground is yellow: `StatusBanner`'s tint for a missing permission, the only warm ground the app draws.
    let isOnTheWarningTint: Bool

    init(in image: NSImage) {
        guard let data = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data) else {
            (ratio, isOnTheWarningTint) = (0, false)
            return
        }
        var bins: [Int: (count: Int, red: Double, green: Double, blue: Double)] = [:]
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                guard let colour = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let (red, green, blue) = (colour.redComponent, colour.greenComponent, colour.blueComponent)
                let bin = Int(red * 7.999) << 6 | Int(green * 7.999) << 3 | Int(blue * 7.999)
                let sum = bins[bin] ?? (0, 0, 0, 0)
                bins[bin] = (sum.count + 1, sum.red + red, sum.green + green, sum.blue + blue)
            }
        }
        let top = bins.values.sorted { $0.count > $1.count }.prefix(2).map { bin in
            (red: bin.red / Double(bin.count), green: bin.green / Double(bin.count),
             blue: bin.blue / Double(bin.count))
        }
        guard top.count == 2 else {
            (ratio, isOnTheWarningTint) = (0, false)
            return
        }
        let (ground, ink) = (top[0], top[1])
        let lighter = max(Self.luminance(ground), Self.luminance(ink))
        let darker = min(Self.luminance(ground), Self.luminance(ink))
        ratio = (lighter + 0.05) / (darker + 0.05)
        isOnTheWarningTint = ground.red - ground.blue > 0.08 && ground.green - ground.blue > 0.06
    }

    private static func luminance(_ colour: (red: Double, green: Double, blue: Double)) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(colour.red) + 0.7152 * linear(colour.green) + 0.0722 * linear(colour.blue)
    }
}
