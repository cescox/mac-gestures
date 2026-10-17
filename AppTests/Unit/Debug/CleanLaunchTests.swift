import Foundation
import Testing

/// Hiding what a debug build has stored, and letting what a test asked for win over the hiding.
/// Every `UserDefaults` shares one `NSArgumentDomain`, so a test restores what it found and the
/// suite is serialized.
@Suite(.serialized) struct CleanLaunchTests {
    private func withArgumentDomainRestored(
        in defaults: UserDefaults, _ body: () -> Void
    ) {
        let original = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        defer { defaults.setVolatileDomain(original, forName: UserDefaults.argumentDomain) }
        body()
    }

    @Test func nothingIsHiddenUnlessTheEnvironmentAsksForIt() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.setPersistentDomain(["isOn": true], forName: suite.name)

        withArgumentDomainRestored(in: suite.defaults) {
            let before = suite.defaults.volatileDomain(forName: UserDefaults.argumentDomain)

            CleanLaunch.hideWhatIsStored(of: suite.name, when: [:], in: suite.defaults)

            let after = suite.defaults.volatileDomain(forName: UserDefaults.argumentDomain)
            #expect(NSDictionary(dictionary: after) == NSDictionary(dictionary: before))
        }
    }

    @Test func everyStoredKeyIsHiddenBehindTheEmptyString() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.setPersistentDomain(
            ["isOn": true, "multiTapInterval": 0.5], forName: suite.name)

        withArgumentDomainRestored(in: suite.defaults) {
            CleanLaunch.hideWhatIsStored(
                of: suite.name, when: [CleanLaunch.variable: "1"], in: suite.defaults)

            let shadow = suite.defaults.volatileDomain(forName: UserDefaults.argumentDomain)
            #expect(shadow["isOn"] as? String == "")
            #expect(shadow["multiTapInterval"] as? String == "")
        }
    }

    /// Hiding alone can only produce a fresh install; a test asks for off in the argument domain.
    @Test func whatWasAlreadyAskedForOutranksTheHiding() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }
        suite.defaults.setPersistentDomain(["isOn": true], forName: suite.name)

        withArgumentDomainRestored(in: suite.defaults) {
            suite.defaults.setVolatileDomain(["isOn": false], forName: UserDefaults.argumentDomain)

            CleanLaunch.hideWhatIsStored(
                of: suite.name, when: [CleanLaunch.variable: "1"], in: suite.defaults)

            let shadow = suite.defaults.volatileDomain(forName: UserDefaults.argumentDomain)
            #expect(shadow["isOn"] as? Bool == false)
        }
    }

    @Test func aKeyNeverStoredButAskedForStillWins() {
        let suite = DefaultsSuite.fresh()
        defer { suite.remove() }

        withArgumentDomainRestored(in: suite.defaults) {
            suite.defaults.setVolatileDomain(
                ["someUnstoredKey": true], forName: UserDefaults.argumentDomain)

            CleanLaunch.hideWhatIsStored(
                of: suite.name, when: [CleanLaunch.variable: "1"], in: suite.defaults)

            let shadow = suite.defaults.volatileDomain(forName: UserDefaults.argumentDomain)
            #expect(shadow["someUnstoredKey"] as? Bool == true)
        }
    }
}
