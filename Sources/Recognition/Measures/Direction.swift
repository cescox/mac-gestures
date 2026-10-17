/// Which way a swipe went: one of the four, never a diagonal, so no swipe is refused for being
/// off-axis. Up is away from the person.
///
/// The raw value is what recordings and stored bindings write, spelled out so a case rename cannot
/// change it.
public enum Direction: String, Hashable, Sendable, CaseIterable {
    case up = "up", down = "down", left = "left", right = "right"
}
