import AppKit
import SwiftUI

/// The app's place in the menu bar: the button, what it wears, and the menu behind it. The menu
/// is written afresh each time it opens; the button has no such moment, so it is redrawn for as
/// long as the app runs.
@MainActor
final class StatusItem {
    private let listening: Listening
    /// Held because a menu does not keep its own delegate alive, and this menu is its own.
    private let menu: StatusMenu

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

    private var pointer: NSPopover?
    private var clicksThatEndThePointer: [Any] = []

    init(listening: Listening, menu: StatusMenu) {
        self.listening = listening
        self.menu = menu
        item.menu = menu
        // Named: the default `Item-0` cannot be told apart by a menu-bar manager keying order on
        // it.
        item.autosaveName = "status-item"

        // Redrawn for as long as this item exists; it is what shows while the menu is closed.
        onEveryChange(self) { statusItem in
            // The mark and the words together: one without the other reports trouble to half its
            // readers.
            let state = statusItem.listening.state
            let image = StatusIcon.image(for: state)
            image.accessibilityDescription = StatusIcon.spoken(for: state)
            statusItem.item.button?.image = image
        }
    }

    /// Points at the button with one line, for somebody who has just finished onboarding. False
    /// when the button is not on screen to point at.
    @discardableResult
    func pointOut() -> Bool {
        guard let button = item.button, button.window?.isVisible == true else { return false }
        endPointing()
        let popover = NSPopover()
        // Not transient: a transient popover swallows the click that closes it, so a first click on
        // the button would only dismiss this instead of opening the menu.
        popover.behavior = .applicationDefined
        let host = NSHostingController(rootView: Pointer())
        // Its own size, or the popover picks one and cuts the line short.
        host.sizingOptions = .preferredContentSize
        popover.contentViewController = host
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        pointer = popover

        // Any click, here or in another app, ends it and still does what it was for.
        let local = NSEvent.addLocalMonitorForEvents(matching: Self.clicks) { [weak self] event in
            MainActor.assumeIsolated { self?.endPointing() }
            return event
        }
        let global = NSEvent.addGlobalMonitorForEvents(matching: Self.clicks) { [weak self] _ in
            MainActor.assumeIsolated { self?.endPointing() }
        }
        clicksThatEndThePointer = [local, global].compactMap { $0 }
        Task { [weak self, weak popover] in
            try? await Task.sleep(for: Self.pointing)
            if let popover, self?.pointer === popover { self?.endPointing() }
        }
        return true
    }

    private func endPointing() {
        pointer?.close()
        pointer = nil
        clicksThatEndThePointer.forEach(NSEvent.removeMonitor)
        clicksThatEndThePointer = []
    }

    private static let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
    /// Long enough to find the button by; nobody has to dismiss it.
    private static let pointing: Duration = .seconds(8)
}

/// The line pointing at the button.
private struct Pointer: View {
    var body: some View {
        Text(Self.line)
            .fixedSize()
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
    }

    private static let line = String(
        localized: "\(Bundle.main.name) is here when you need it",
        comment: """
            A one-line bubble pointing at the app's icon in the menu bar, once onboarding ends: \
            the app has no Dock icon, so this is where it is found again. %@ is the app's name.
            """)
}
