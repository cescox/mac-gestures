import AppKit
import Foundation
import Testing

@MainActor @Suite struct WindowTests {
    // MARK: - Keyboard traversal

    /// The loop the window walks takes toolbar items in after the content, but not a titlebar
    /// accessory, so a switch placed as one is never reached from the keyboard.
    @Test func theSwitchIsOnTabsPath() throws {
        let app = AppParts()
        defer { app.remove() }
        let controller = app.newWindow()
        let window = try #require(controller.window)
        Self.settle()
        let frame = try #require(window.contentView?.superview)
        let toolbarSwitch = try #require(Self.descendants(of: frame).first { $0 is NSSwitch })

        let start = try #require(Self.descendants(of: window).first { $0.canBecomeKeyView && $0 !== toolbarSwitch })
        window.makeFirstResponder(start)
        var reached = false
        for _ in 0..<40 where !reached {
            window.sendEvent(Self.tab(in: window, backwards: false))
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
        let toolbarSwitch = try #require(Self.descendants(of: frame).first { $0 is NSSwitch })

        let placed = toolbarSwitch.convert(toolbarSwitch.bounds, to: nil)
        #expect(!window.isVisible)
        #expect(window.frame.width - placed.maxX == window.frame.height - placed.maxY)
    }

    // MARK: - What closing it leaves behind

    // The app is a login item and the window opens and closes over weeks: one that stayed alive
    // would keep drawing. `close()` on a window never ordered onto a screen posts nothing, so what
    // is checked is the state a close leaves behind.

    @Test func aWindowNobodyHoldsIsFreed() {
        let app = AppParts()
        defer { app.remove() }

        #expect(isFreed { app.newWindow() })
    }

    /// The one test that puts a window on screen: a sheet cannot be raised over one that is not.
    /// Awaited rather than pumped: the sheet ends on the next turn of the main actor, which
    /// cannot run inside this one.
    @Test func aWindowThatShowedOnboardingIsFreedWithItsSheetOnceOnboardingEnds() async throws {
        let app = AppParts()
        defer { app.remove() }
        let onboarding = try #require(app.owedOnboarding())
        weak var window: Window?
        weak var parent: NSWindow?
        weak var sheet: NSWindow?

        autoreleasepool {
            let shown = app.newWindow()
            OnboardingSheet.raise(onboarding, over: shown)
            window = shown
            parent = shown.window
            sheet = shown.window?.attachedSheet
        }
        try #require(sheet != nil)
        onboarding.skip()
        _ = onboarding.finish()

        #expect(await eventually { window == nil })
        #expect(await eventually { sheet == nil })

        // Raising a sheet puts its window on screen, where AppKit holds it until its closing has
        // run, a few turns later.
        parent?.close()
        #expect(await eventually { parent == nil })
    }

    // MARK: - Helpers

    private static func settle() {
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.3))
    }

    private static func descendants(of window: NSWindow) -> [NSView] {
        window.contentView.map(descendants(of:)) ?? []
    }

    private static func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants(of:))
    }

    private static func tab(in window: NSWindow, backwards: Bool) -> NSEvent {
        .keyPress(48, typing: backwards ? "\u{19}" : "\t", holding: backwards ? [.shift] : [], in: window)
    }
}
