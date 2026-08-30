import XCTest

/// What Apple's accessibility audit says about every screen a person can reach.
@MainActor
final class AccessibilityTests: UITestCase {
    /// Every page in turn, then the status item's menu, in one launch.
    /// The permission sheet is not audited here: a test may not revoke a permission this machine
    /// has granted.
    func testWhatTheAppPutsOnScreenPassesApplesAudit() throws {
        let app = XCUIApplication.launched()
        let window = app.openSettings()
        let accepting = Self.accepting(theSystemsOwn: window)

        try XCTContext.runActivity(named: RowID.gesture(3)) { _ in
            try app.performAccessibilityAudit(accepting)
        }
        for page in [RowID.gesture(4), RowID.gesture(5), RowID.tapTuning, RowID.general] {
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

    /// The permission sheet and the banner a refused permission puts up, in a launch of its own.
    func testWhatTheAppShowsWhenItCannotWorkPassesApplesAudit() throws {
        let app = XCUIApplication.launched(refusingInputMonitoring: true)
        let window = app.windows.firstMatch
        XCTAssertTrue(window.isThere(), "a launch that cannot work put no window on screen")
        let accepting = Self.accepting(theSystemsOwn: window)

        let sheet = window.sheets.firstMatch
        XCTAssertTrue(sheet.isThere(), "nothing came up to say the permission is missing")
        // No contrast under a sheet: macOS dims the inactive window behind it.
        try XCTContext.runActivity(named: "permission sheet") { _ in
            try app.performAccessibilityAudit(for: .all.subtracting(.contrast), accepting)
        }

        sheet.buttons["Not Now"].click()
        try XCTContext.runActivity(named: "banner") { _ in
            try app.performAccessibilityAudit(accepting)
        }
    }

    /// The findings accepted because macOS draws the element, not the app: contrast the audit
    /// misreads or macOS dims, missing descriptions on its own views, its titlebar buttons'
    /// parent/child, and a click action on a disabled control.
    /// Keyed to *disabled*, never to one control: a reachable one with no action still fails.
    private static func accepting(
        theSystemsOwn window: XCUIElement
    ) -> (XCUIAccessibilityAuditIssue) -> Bool {
        let titlebarButtons = window.buttons
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "_XCUI:"))
            .allElementsBoundByIndex
            .map(\.frame)

        return { issue in
            guard let element = issue.element else { return false }
            if issue.auditType.contains(.contrast) {
                return !element.isEnabled || Contrast.ratio(in: element.screenshot().image) >= 4.5
            }
            if issue.auditType.contains(.sufficientElementDescription) {
                return element.elementType == .touchBar
            }
            if issue.auditType.contains(.action) {
                return !element.isEnabled
            }
            if issue.auditType.contains(.parentChild) {
                return titlebarButtons.contains { $0.contains(element.frame) }
            }
            return false
        }
    }
}

/// The audit's own contrast arithmetic, with shades of one colour counted as one.
private enum Contrast {
    /// The contrast between the two most common colours, by the audit's formula, binned coarsely so
    /// a shaded background stays one colour. Zero for fewer than two colours.
    static func ratio(in image: NSImage) -> Double {
        guard let data = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: data) else { return 0 }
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
            luminance(red: bin.red / Double(bin.count), green: bin.green / Double(bin.count),
                      blue: bin.blue / Double(bin.count))
        }
        guard top.count == 2 else { return 0 }
        return (max(top[0], top[1]) + 0.05) / (min(top[0], top[1]) + 0.05)
    }

    private static func luminance(red: Double, green: Double, blue: Double) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
