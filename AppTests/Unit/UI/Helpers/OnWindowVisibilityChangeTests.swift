import AppKit
import SwiftUI
import Testing

/// The test host's windows are never reported visible, so being seen is checked on the running app.
@MainActor @Suite struct OnWindowVisibilityChangeTests {
    @Test func aWindowNeverShownCannotBeSeen() async {
        let told = Told()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 200), styleMask: [.titled],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(
            rootView: Color.clear.onWindowVisibilityChange { told.last = $0 })

        #expect(await eventually { told.last == false })
        withExtendedLifetime(window) {}
    }

    @MainActor private final class Told {
        var last: Bool?
    }
}
