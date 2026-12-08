import Testing

/// Which strip the window shows for each state: the permission outranks the switch, as the state
/// already does, and a working app shows none.
@MainActor @Suite struct StatusBannerTests {
    @Test func eachStateShowsItsOwnStripOrNone() {
        #expect(StatusBanner.Kind(.permissionMissing) == .permissionMissing)
        #expect(StatusBanner.Kind(.switchedOff) == .switchedOff)
        #expect(StatusBanner.Kind(.watching) == nil)
        #expect(StatusBanner.Kind(.notStarted) == nil)
    }
}
