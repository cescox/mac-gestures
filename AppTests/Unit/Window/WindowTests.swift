import AppKit
import Foundation
import Recognition
import Testing

/// The order Tab and Shift-Tab walk is the window's to keep, and where the switch stands.
@MainActor @Suite struct WindowTests {
    /// Picking an action summons its controls onto the row after layout, so the Tab loop must be
    /// rebuilt then, not only built when the window opens.
    @Test func aControlAddedAfterTheWindowOpenedIsReachedBothWays() throws {
        let parts = WindowParts()
        let controller = parts.window()
        let window = try #require(controller.window)
        Self.settle()

        guard case let .gesture(fingers) = Page.opening else {
            Issue.record("the opening page has no action rows to bind on")
            return
        }
        parts.boundActions[Gesture.taps(fingers: fingers, count: 2)] = .modifier(.rightCommand)
        Self.settle()
        let popUps = Self.descendants(of: window).compactMap { $0 as? LabelOnlyPopUp }.filter(\.canBecomeKeyView)
        let (key, entry) = try (#require(popUps.first), #require(popUps.last))
        try #require(popUps.count == 2)

        window.makeFirstResponder(key)
        window.sendEvent(Self.tab(in: window, backwards: false))
        #expect(window.firstResponder === entry)

        window.makeFirstResponder(entry)
        window.sendEvent(Self.tab(in: window, backwards: true))
        #expect(window.firstResponder === key)
    }

    /// The loop takes toolbar items in after the content, but not a titlebar accessory, so a switch
    /// placed as one could be clicked but never reached from the keyboard.
    @Test func theSwitchIsOnTabsPath() throws {
        let parts = WindowParts()
        let controller = parts.window()
        let window = try #require(controller.window)
        Self.settle()
        guard case let .gesture(fingers) = Page.opening else {
            Issue.record("the opening page has no action rows to bind on")
            return
        }
        parts.boundActions[Gesture.taps(fingers: fingers, count: 2)] = .modifier(.rightCommand)
        Self.settle()
        let frame = try #require(window.contentView?.superview)
        let toolbarSwitch = try #require(Self.descendants(of: frame).first { $0 is NSSwitch })
        let popUps = Self.descendants(of: window).compactMap { $0 as? LabelOnlyPopUp }.filter(\.canBecomeKeyView)
        let popUp = try #require(popUps.first)

        window.makeFirstResponder(popUp)
        var reached = false
        for _ in 0..<20 where !reached {
            window.sendEvent(Self.tab(in: window, backwards: false))
            reached = window.firstResponder === toolbarSwitch
        }
        #expect(reached)
    }

    /// Its place is read off the toolbar's layout, and a size corrected inside that layout is one
    /// the toolbar keeps to itself.
    @Test func theSwitchStandsOffTheEdgeBeforeTheWindowIsShown() throws {
        let parts = WindowParts()
        let controller = parts.window()
        let window = try #require(controller.window)
        let frame = try #require(window.contentView?.superview)
        let toolbarSwitch = try #require(Self.descendants(of: frame).first { $0 is NSSwitch })

        let placed = toolbarSwitch.convert(toolbarSwitch.bounds, to: nil)
        #expect(!window.isVisible)
        #expect(window.frame.width - placed.maxX == window.frame.height - placed.maxY)
    }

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
