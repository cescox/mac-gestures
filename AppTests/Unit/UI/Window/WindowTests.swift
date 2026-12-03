import AppKit
import Foundation
import Testing

@MainActor @Suite struct WindowTests {
    // MARK: - Keyboard traversal

    /// The loop the window walks takes toolbar items in after the content, but not a titlebar
    /// accessory. Walked a step at a time, not by posting Tab: a window in a test is never key, and
    /// one that is not key leaves Tab from a control unanswered.
    @Test func theSwitchIsOnTabsPath() throws {
        let app = AppParts()
        defer { app.remove() }
        let controller = app.newWindow()
        let window = try #require(controller.window)
        Self.settle()
        let frame = try #require(window.contentView?.superview)
        let toolbarSwitch = try #require(frame.descendants.first { $0 is NSSwitch })

        let start = try #require(window.contentView?.descendants.first { $0.canBecomeKeyView && $0 !== toolbarSwitch })
        window.makeFirstResponder(start)
        var reached = false
        for _ in 0..<40 where !reached {
            window.selectNextKeyView(nil)
            reached = window.firstResponder === toolbarSwitch
        }
        #expect(reached)
    }


    // MARK: - Where the switch stands

    /// Its place is read off the toolbar's layout, and a size corrected inside that layout is one
    /// the toolbar keeps to itself.
    @Test func theSwitchStandsOffTheEdgeBeforeTheWindowIsShown() throws {
        let app = AppParts()
        defer { app.remove() }
        let controller = app.newWindow()
        let window = try #require(controller.window)
        let frame = try #require(window.contentView?.superview)
        let toolbarSwitch = try #require(frame.descendants.first { $0 is NSSwitch })

        // What is drawn: a frame can reach past it, as on macOS 15.
        let holder = try #require(toolbarSwitch.superview)
        let placed = holder.convert(toolbarSwitch.alignmentRect(forFrame: toolbarSwitch.frame), to: nil)
        #expect(!window.isVisible)
        #expect(window.frame.width - placed.maxX == window.frame.height - placed.maxY)
    }

    // MARK: - What closing it leaves behind

    // The app is a login item and the window opens and closes over weeks: one that stayed alive
    // would keep answering every change it observes. `close()` on a window never ordered onto a
    // screen posts nothing, so what is checked is the state a close leaves behind. The UI suite's
    // `testClosingTheWindowReleasesIt` cannot see whether the old window is still there.
    @Test func aWindowNobodyHoldsIsFreed() {
        let app = AppParts()
        defer { app.remove() }

        #expect(isFreed { app.newWindow() })
    }

    /// AppKit keeps the last key window until another becomes key, and a window kept with its
    /// content goes on laying out the pad. The test plays AppKit's part by holding the window. On
    /// screen, because a close posts nothing for a window that never was.
    @Test func aClosedWindowLetsGoOfItsContentWhileTheWindowIsHeld() async throws {
        let app = AppParts()
        defer { app.remove() }
        var held: NSWindow?
        weak var content: NSViewController?
        var hadContent = false

        autoreleasepool {
            let shown = app.newWindow()
            held = shown.window
            content = shown.window?.contentViewController
            hadContent = content != nil
            shown.window?.orderFront(nil)
            shown.window?.close()
        }
        try #require(hadContent)

        #expect(await eventually { content == nil })
        withExtendedLifetime(held) {}
    }

    // MARK: - Helpers

    private static func settle() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }
}
