import CoreGraphics

/// One key event on its way out: a key going down or coming up, with the modifier flags in force.
struct Keystroke: Equatable, Sendable {
    let key: CGKeyCode
    let isDown: Bool
    let flags: CGEventFlags
}
