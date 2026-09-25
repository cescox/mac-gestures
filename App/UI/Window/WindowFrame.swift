import AppKit

/// Where the window opens: centred the first time, and wherever it was left after that. The
/// frame lives in preferences, under a key AppKit writes and this is the one place that names.
@MainActor
enum WindowFrame {
    static let name = NSWindow.FrameAutosaveName("Window")
    /// The preference AppKit writes the frame to, spelled as AppKit spells it; `NSWindow` will not
    /// say what it stored.
    static let key = "NSWindow Frame \(name)"

    static func restore(_ window: NSWindow) {
        // Centred first, so a launch with nothing remembered does not open in the corner.
        window.center()
        forgetStaleTiling()
        window.setFrameAutosaveName(name)
        window.setFrameUsingName(name)
    }

    /// Drops the tiling macOS stores beside the frame once the frame shows a resize out of it:
    /// a tiled window resized would still reopen in its tile. A frame shorter than the screen area
    /// it was stored against has been resized; one at full height stays a tile. A value that is not
    /// the frame's eight numbers is left alone.
    static func forgetStaleTiling(in defaults: UserDefaults = .standard) {
        guard let stored = defaults.string(forKey: key) else { return }
        let fields = stored.split(separator: " ")
        guard fields.count > 8 else { return }
        let numbers = fields.prefix(8).compactMap { Double($0) }
        // The frame's height against the height of the screen area it was stored against.
        guard numbers.count == 8, numbers[3] < numbers[7] else { return }
        defaults.set(fields.prefix(8).joined(separator: " "), forKey: key)
    }
}
