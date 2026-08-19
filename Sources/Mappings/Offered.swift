/// What the product lets someone bind an action to.
///
/// Outside the recogniser, which counts taps without a ceiling: a gesture deeper than anything
/// offered is discarded. A module of its own because the app and the scorer both need it.
public enum Offered {
    /// The finger counts an action can be bound to. One and two belong to the system.
    public static let fingers = [3, 4, 5]

    /// Every tap count from one up to this is offered.
    public static let tapCeiling = 3
}
