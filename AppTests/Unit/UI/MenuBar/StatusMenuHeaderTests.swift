import AppKit
import Testing

/// The window is a stand-in that records what it was told; no app is launched.
@MainActor
@Suite struct StatusMenuHeaderTests {
    /// The switch draws in the accent colour only while its window is key, and a menu's window
    /// never is. Nothing else would notice that line going missing.
    @Test func theRowTellsTheWindowItLandsInThatItIsKey() {
        let app = AppParts()
        defer { app.remove() }
        let header = StatusMenuHeader(listening: app.listening, settingsStore: app.settingsStore)
        let window = RecordingWindow(
            contentRect: .zero, styleMask: [], backing: .buffered, defer: true)

        header.viewWillMove(toWindow: window)

        #expect(window.wasToldItIsKey)
    }

    /// AppKit says nowhere where a menu draws an item's title, so the row's inset is measured, and
    /// a macOS that moves the titles leaves the name out of line. Needs the menu on screen, and
    /// reads AppKit's own views by a class name it does not publish.
    @Test func theNameStartsWhereTheItemTitlesDo() throws {
        let app = AppParts()
        defer { app.remove() }
        let menu = app.statusMenu
        var name: CGFloat?
        var title: CGFloat?

        // Read again until the menu has drawn both, which a slow Mac takes longer than a glance to
        // do, and given up on after a few seconds, so a macOS that renames the views fails the test
        // rather than holding it open.
        let deadline = Date.now.addingTimeInterval(5)
        let reading = Timer(timeInterval: 0.1, repeats: true) { timer in
            let done = MainActor.assumeIsolated { () -> Bool in
                let quit = Self.open?.items.last?.title
                for window in NSApp.windows where window.isVisible {
                    for field in window.contentView?.descendants.compactMap({ $0 as? NSTextField }) ?? [] {
                        // Frame against frame: both are text fields, set in from their own edge by
                        // the same amount.
                        if let header = field.superview as? StatusMenuHeader, field.stringValue == Bundle.main.name {
                            name = header.convert(field.frame, to: nil).minX
                        } else if "\(type(of: field))" == "_NSMenuItemTextField", field.stringValue == quit {
                            title = field.convert(field.bounds, to: nil).minX
                        }
                    }
                }
                guard name != nil && title != nil || Date.now > deadline else { return false }
                Self.open?.cancelTracking()
                return true
            }
            if done { timer.invalidate() }
        }
        RunLoop.main.add(reading, forMode: .eventTracking)
        Self.open = menu
        menu.popUp(positioning: nil, at: NSPoint(x: 200, y: 400), in: nil)
        Self.open = nil

        let nameEdge = try #require(name)
        let titleEdge = try #require(title)
        #expect(nameEdge == titleEdge, "the name starts at \(nameEdge), the titles at \(titleEdge)")
    }

    private static var open: NSMenu?
}

/// A window that records being told it became key, which a menu's window never does. Not passed to
/// `super`: only the fact that it was told matters.
@MainActor
private final class RecordingWindow: NSWindow {
    var wasToldItIsKey = false

    override func becomeKey() { wasToldItIsKey = true }
}
