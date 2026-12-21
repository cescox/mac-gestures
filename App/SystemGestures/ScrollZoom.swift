import CoreGraphics
import Foundation
import Observation

/// Accessibility Zoom's scroll gesture. While it is on, moving fingers on the trackpad with its
/// modifier held zooms the screen, and macOS takes the move before any app or event tap sees it,
/// so Middle Drag cannot drag with that key down. Kept current as System Settings writes it.
@MainActor
@Observable
final class ScrollZoom {
    /// The key that zooms, or nil while the gesture is off.
    private(set) var modifiers: KeyCombination.Modifiers?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var watch: DefaultsWatch?

    init(domain: String = "com.apple.universalaccess") {
        defaults = UserDefaults(suiteName: domain)!
        // Watched before reading: a write landing between the two would be in neither.
        watch = DefaultsWatch(defaults, keys: [Self.toggle, Self.modifier]) { [weak self] in
            self?.read()
        }
        read()
    }

    private func read() {
        guard defaults.bool(forKey: Self.toggle) else {
            modifiers = nil
            return
        }
        // Unwritten until the pop-up is first moved off Control.
        let flags = (defaults.object(forKey: Self.modifier) as? NSNumber)
            .map { CGEventFlags(rawValue: $0.uint64Value) } ?? .maskControl
        modifiers = KeyCombination.Modifiers(flags: flags)
    }

    private static let toggle = "closeViewScrollWheelToggle"
    private static let modifier = "closeViewScrollWheelModifiersInt"
}
