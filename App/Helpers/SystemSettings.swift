import AppKit
import CoreGraphics
import Foundation

/// The System Settings panes the app sends a person to.
///
/// The legacy preference-pane identifiers, which macOS keeps wired to the modern panes back to the
/// oldest macOS supported. Force-unwrapped: one that will not parse fails on first use, in testing.
enum SystemSettings {
    /// Privacy & Security at the Accessibility list.
    static let accessibility = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )!

    /// The Trackpad pane, as deep as a link goes: a `SystemOption`'s `heading` and `name` carry the
    /// rest of the way.
    static let trackpad = URL(string: "x-apple.systempreferences:com.apple.preference.trackpad")!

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
