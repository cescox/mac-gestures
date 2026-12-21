import Clocks
import Foundation

/// The app as a launch builds it, over domains and stand-ins of the test's own; `remove()` when the
/// test ends. The permission is a switch the test moves, the clocks are the test's, no event tap
/// is created, the updater is a stand-in already answered unless told otherwise, and the debug
/// tools are absent unless handed in.
@MainActor final class AppParts {
    let domains: Domains
    let assembly: Assembly
    let permissionSwitch: PermissionSwitch
    let posting = PostingRecorder()
    let deadlines = HandWoundClock()
    let installClock = HandWoundClock()
    let updater: UpdaterStandIn

    var listening: Listening { assembly.listening }
    var settingsStore: SettingsStore { assembly.settingsStore }
    var boundActions: BoundActions { assembly.boundActions }
    var statusMenu: StatusMenu { assembly.statusMenu }
    var updates: Updates { assembly.updates }

    var broughtToFront: Int { fronts.value }
    private let fronts = Count()
    private final class Count { var value = 0 }

    init(
        domains: Domains = Domains(), allowed: Bool = true, route: Permission.Route = .switchOn,
        isOn: Bool = true, automaticUpdates: Bool? = false, secondsIdle: TimeInterval = 0,
        debugTools: DebugTools? = nil
    ) {
        self.domains = domains
        domains.app.defaults.set(isOn, forKey: "isOn")
        permissionSwitch = PermissionSwitch(allowed: allowed, route: route)
        let updater = UpdaterStandIn(isAutomatic: automaticUpdates)
        self.updater = updater
        let fronts = fronts
        assembly = Assembly(on: Assembly.Machine(
            defaults: domains.app.defaults,
            systemOptions: domains.options(),
            scrollZoom: domains.scrollZoom(),
            permission: permissionSwitch.permission,
            startTaps: { _ in true },
            stopTaps: { _ in },
            retryClock: HandWoundClock(),
            deadlineClock: deadlines,
            bringToFront: { fronts.value += 1 },
            posting: posting,
            trackingSpeed: { 1 },
            updater: updater,
            installClock: installClock,
            secondsIdle: { secondsIdle },
            debugTools: debugTools))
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
