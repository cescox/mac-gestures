import AppKit
import CoreGraphics
import Foundation

/// System Settings as the app reaches it: the link to a pane, and opening one and waiting for its
/// window.
enum SystemSettings {
    /// Privacy & Security at the Accessibility list.
    static let accessibility = link(to: "com.apple.preference.security?Privacy_Accessibility")

    /// The link that opens the pane `identifier` names. The legacy preference-pane identifiers,
    /// which macOS keeps wired to the modern panes back to the oldest macOS this app runs on.
    /// Force-unwrapped: an identifier that will not parse is a typo, and should fail on the first
    /// press.
    static func link(to identifier: String) -> URL {
        URL(string: "x-apple.systempreferences:\(identifier)")!
    }

    /// Opens `pane`, and returns once System Settings is in front with a window on screen, or once
    /// `patience` has run out. The window, not the app: macOS reports System Settings in front
    /// about a second before its window exists, and anything put on screen then is covered. Read by
    /// owner and layer alone, which needs no permission.
    static func open(_ pane: URL) async {
        NSWorkspace.shared.open(pane)
        let deadline = Date.now.addingTimeInterval(patience)
        while !isOnScreen, Date.now < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    /// How long `open` waits for the window. A starting point, with room for a slow Mac.
    private static let patience: TimeInterval = 5

    /// System Settings' own identifier.
    private static let bundleIdentifier = "com.apple.systempreferences"

    /// Whether System Settings is the app in front and has an ordinary window on screen.
    private static var isOnScreen: Bool {
        guard
            let front = NSWorkspace.shared.frontmostApplication,
            front.bundleIdentifier == bundleIdentifier,
            let windows = CGWindowListCopyWindowInfo(
                [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return false }
        return windows.contains { window in
            window[kCGWindowOwnerPID as String] as? pid_t == front.processIdentifier
                && window[kCGWindowLayer as String] as? Int == 0
        }
    }
}
