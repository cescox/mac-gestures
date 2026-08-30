import Foundation
import Testing

/// The marker that says the app has run on this Mac before.
@Suite struct FirstLaunchTests {
    private func freshDefaults() -> UserDefaults {
        let suite = "FirstLaunchTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    /// A launch that answered true and forgot to record it would open a window at every login.
    @Test func isTrueOnceAndFalseEveryTimeAfter() {
        let defaults = freshDefaults()

        #expect(FirstLaunch.isThis(defaults))
        #expect(!FirstLaunch.isThis(defaults))
        #expect(!FirstLaunch.isThis(defaults))
    }

    @Test func aDomainThatKnowsNothingIsAFirstLaunch() {
        #expect(FirstLaunch.isThis(freshDefaults()))
    }
}
