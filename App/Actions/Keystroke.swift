import CoreGraphics

/// One key event on its way out: a key going down or up, and the modifier flags in force.
/// A value rather than a `CGEvent`, so a test can read back what the app decided to send.
struct Keystroke: Equatable, Sendable {
    let key: CGKeyCode
    let isDown: Bool
    let flags: CGEventFlags
}
