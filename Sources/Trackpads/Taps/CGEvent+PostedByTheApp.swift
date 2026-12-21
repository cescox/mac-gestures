import CoreGraphics

/// The mark on every event the app posts, so neither of its taps reads one as the person's: a click
/// posted in macOS's place would otherwise be taken by the filter, or heard as a new press.
extension CGEvent {
    public func markPostedByTheApp() {
        setIntegerValueField(.eventSourceUserData, value: Self.postedByTheApp)
    }

    public var isPostedByTheApp: Bool {
        getIntegerValueField(.eventSourceUserData) == Self.postedByTheApp
    }

    /// Any value another poster is unlikely to choose.
    private static let postedByTheApp: Int64 = 0x7472_6770
}
