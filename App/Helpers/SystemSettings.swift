import AppKit
import CoreGraphics
import Foundation

/// System Settings as the app reaches it: the link to a pane or to where a setting is, opening one,
/// and where its windows are while it is in front.
enum SystemSettings {
    /// Privacy & Security at the Accessibility list.
    static let accessibility = link(to: "com.apple.preference.security?Privacy_Accessibility")

    /// Where a setting the app reads is changed. Every anchor must be one macOS answers to: an
    /// unknown one opens the pane wherever it was left.
    enum Location: CaseIterable, Sendable {
        /// The Trackpad pane's Point & Click tab, where Look up is.
        case pointAndClick
        /// The Trackpad pane's More Gestures tab, where every swipe option is.
        case moreGestures
        /// Accessibility's Pointer Control, which holds Three Finger Drag.
        case pointerControl
        /// Accessibility's Zoom, which holds its scroll gesture.
        case zoom

        var url: URL {
            switch self {
            case .pointAndClick:
                SystemSettings.link(to: "com.apple.preference.trackpad?PointAndClick")
            case .moreGestures:
                SystemSettings.link(to: "com.apple.preference.trackpad?MoreGestures")
            case .pointerControl:
                SystemSettings.link(to: "com.apple.preference.universalaccess?PointerControl")
            case .zoom:
                SystemSettings.link(to: "com.apple.preference.universalaccess?Zoom")
            }
        }
    }

    /// What the Trackpad pane calls `key` in the app's language, or nil where this macOS keeps its
    /// words elsewhere. macOS renames settings between releases, so the pane is asked first.
    nonisolated static func trackpadName(_ key: String) -> String? {
        trackpadNames[key]
    }

    /// Read once, in the app's language only: the pane's table holds every language.
    nonisolated private static let trackpadNames: [String: String] = {
        let table = NSDictionary(
            contentsOfFile: "/System/Library/ExtensionKit/Extensions/TrackpadExtension.appex"
                + "/Contents/Resources/Localizable.loctable") as? [String: Any]
        let language = Bundle.main.preferredLocalizations.first ?? "en"
        return (table?[language] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]
    }()

    /// The link that opens the pane `identifier` names. The legacy preference-pane identifiers,
    /// which macOS keeps wired to the modern panes back to the oldest macOS this app runs on.
    /// Force-unwrapped: an identifier that will not parse is a typo, and should fail on the first
    /// press.
    static func link(to identifier: String) -> URL {
        URL(string: "x-apple.systempreferences:\(identifier)")!
    }

    /// Opens `pane`, and returns once System Settings is in front with a window on screen, or once
    /// `patience` has run out. The window, not the app: macOS reports System Settings in front
    /// about a second before its window exists, and anything put on screen then is covered.
    static func open(_ pane: URL) async {
        NSWorkspace.shared.open(pane)
        let deadline = Date.now.addingTimeInterval(patience)
        while windowInFront == nil, Date.now < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    /// How long `open` waits for the window. A starting point.
    private static let patience: TimeInterval = 5

    /// System Settings' own identifier.
    private static let bundleIdentifier = "com.apple.systempreferences"

    /// System Settings' window at one look: where it is, and the bounds of every window it has on
    /// screen, its own and any sheet's.
    struct Window: Equatable {
        /// In AppKit's screen coordinates.
        let frame: NSRect
        let windows: [CGRect]
    }

    /// System Settings' window while System Settings is the app in front, or nil. Read by owner and
    /// layer alone, which needs no permission.
    static var windowInFront: Window? {
        guard
            let front = NSWorkspace.shared.frontmostApplication,
            front.bundleIdentifier == bundleIdentifier
        else { return nil }
        let bounds = ordinaryWindows(of: front.processIdentifier).compactMap {
            ($0[kCGWindowBounds as String] as? NSDictionary).flatMap {
                CGRect(dictionaryRepresentation: $0)
            }
        }
        guard
            // The widest: a sheet is a window of its own, narrower than the one it sits on and
            // sometimes taller.
            let rect = bounds.max(by: { $0.width < $1.width }),
            let primary = NSScreen.screens.first
        else { return nil }
        // Window bounds count down from the primary screen's top; AppKit counts up from its foot.
        let frame = NSRect(
            x: rect.minX, y: primary.frame.maxY - rect.maxY, width: rect.width, height: rect.height)
        return Window(frame: frame, windows: bounds)
    }

    /// Whether System Settings is running, with a window on screen or not.
    static var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    /// The windows `process` has on screen at the ordinary level, front to back.
    private static func ordinaryWindows(of process: pid_t) -> [[String: Any]] {
        let windows = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        return (windows ?? []).filter { window in
            window[kCGWindowOwnerPID as String] as? pid_t == process
                && window[kCGWindowLayer as String] as? Int == 0
        }
    }
}
