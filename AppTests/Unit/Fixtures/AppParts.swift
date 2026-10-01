import Clocks
import Foundation
import Recordings

/// The app as a launch builds it, over domains and stand-ins of the test's own; `remove()` when the
/// test ends. The permission is a switch the test moves, `Listening`'s retry runs on a clock nobody
/// winds, no event tap is created, and the log writes nowhere.
@MainActor final class AppParts {
    let domains: Domains
    let assembly: Assembly
    let permissionSwitch: PermissionSwitch

    var listening: Listening { assembly.listening }
    var settingsStore: SettingsStore { assembly.settingsStore }
    var boundActions: BoundActions { assembly.boundActions }
    var statusMenu: StatusMenu { assembly.statusMenu }

    var broughtToFront: Int { fronts.value }
    private let fronts = Count()
    private final class Count { var value = 0 }

    init(
        domains: Domains = Domains(), allowed: Bool = true, isOn: Bool = true,
        recording: Recording.Writer? = nil, summary: DebugSummary? = nil
    ) {
        self.domains = domains
        domains.app.defaults.set(isOn, forKey: "isOn")
        permissionSwitch = PermissionSwitch(allowed: allowed)
        let fronts = fronts
        assembly = Assembly(on: Assembly.Machine(
            defaults: domains.app.defaults,
            systemOptions: domains.options(),
            permission: permissionSwitch.permission,
            startTaps: { _ in true },
            stopTaps: { _ in },
            retryClock: HandWoundClock(),
            bringToFront: { fronts.value += 1 },
            log: DebugLog { _ in },
            recording: recording,
            summary: summary,
            marker: nil))
    }

    /// A window over the app's objects at a first launch's size. The saved frame is forgotten
    /// first, or it would open at whatever size an earlier test left.
    func newWindow() -> Window {
        UserDefaults.standard.removeObject(forKey: WindowFrame.key)
        return assembly.newWindow()
    }

    func owedOnboarding() -> Onboarding? { assembly.owedOnboarding() }

    func remove() { domains.remove() }
}
