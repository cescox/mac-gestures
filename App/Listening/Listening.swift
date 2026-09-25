import Clocks
import Foundation
import Observation

/// Keeps the monitor running while the app is on and allowed. A tap keeps the permission it was
/// created under, so a grant means a new tap. A failed start is not read as a missing permission.
@MainActor
@Observable
final class Listening {
    /// Whether the app is meant to be listening. Distinct from `isListening`: a tap that cannot
    /// start yet is retried, one switched off is not.
    private(set) var isOn: Bool

    private(set) var isListening = false

    enum State {
        case watching
        case notStarted
        case switchedOff
        case permissionMissing
    }

    /// Asked of the permission on every read. The permission outranks the switch, so a missing one
    /// is never hidden while the app is off.
    var state: State {
        guard permission.isAllowed else { return .permissionMissing }
        guard isOn else { return .switchedOff }
        return isListening ? .watching : .notStarted
    }

    /// How often a failed start is attempted again.
    private static let retriesEvery: TimeInterval = 1

    private let start: @MainActor () -> Bool
    private let stop: @MainActor () -> Void
    private let clock: Scheduling
    private let permission: AccessibilityPermission
    /// The permission's answer as last acted on, so a grant is told apart from a read that has not
    /// moved.
    @ObservationIgnored private var heardAllowed: Bool

    /// Takes the retry rather than owning a timer. Builds and starts nothing: `attempt` is the
    /// caller's to make once the graph exists. `isOn` starts wherever the caller says, so a
    /// relaunch with the switch off does not attempt the tap.
    init(
        start: @escaping @MainActor () -> Bool,
        stop: @escaping @MainActor () -> Void,
        clock: Scheduling,
        isOn: Bool = true,
        permission: AccessibilityPermission
    ) {
        self.start = start
        self.stop = stop
        self.clock = clock
        self.isOn = isOn
        self.permission = permission
        heardAllowed = permission.isAllowed

        onEveryChange(self) { listening in
            let allowed = listening.permission.isAllowed
            defer { listening.heardAllowed = allowed }
            if allowed, !listening.heardAllowed { listening.permissionGranted() }
        }
    }

    func switchOn() {
        guard !isOn else { return }
        isOn = true
        attempt()
    }

    func switchOff() {
        guard isOn else { return }
        isOn = false
        standDown()
    }

    /// Not allowed is not a failure and nothing is retried: creating a tap without the permission
    /// raises the Input Monitoring prompt. The grant starts the tap this refused.
    func attempt() {
        guard isOn else { return }
        guard permission.isAllowed else { return clock.cancel() }
        guard !isListening else { return }
        isListening = start()

        if isListening {
            clock.cancel()
        } else {
            clock.schedule(in: Self.retriesEvery, repeats: true) { [weak self] in self?.attempt() }
        }
    }

    /// Replaces the tap so it carries the grant, or builds the first one. Nothing while switched
    /// off.
    private func permissionGranted() {
        guard isOn else { return }
        if isListening {
            stop()
            isListening = false
        }
        attempt()
    }

    /// Off has to mean off: a retry left running would restart the sensor.
    private func standDown() {
        clock.cancel()
        stop()
        isListening = false
    }
}

extension Listening.State {
    /// One line per state, the one mapping the menu and the menu bar icon share.
    var name: String {
        switch self {
        case .switchedOff:
            return String(
                localized: "Off",
                comment: """
                    That the app is switched off. Under the app's name at the top of the status-bar menu \
                    beside the switch, and spoken after the app's name as the menu bar icon's \
                    description. The app is not watching the trackpad because the person turned it \
                    off — this is not a fault and nothing offers a remedy.
                    """
            )
        case .permissionMissing:
            return String(
                localized: "Not seeing your trackpad",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, and \
                    spoken after the app's name as the menu bar icon's description, while macOS \
                    is not allowing the app to watch the trackpad, whether the app is switched on or \
                    off. The menu item directly below offers the remedy, so this one only names \
                    the situation.
                    """
            )
        case .notStarted:
            return String(
                localized: "Not started",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, when the app \
                    is switched on and allowed but its trackpad tap did not start. Rare, and \
                    retried every second, so the line usually replaces itself.
                    """
            )
        case .watching:
            return String(
                localized: "Watching your trackpad",
                comment: """
                    Under the app's name at the top of the status-bar menu, beside the switch, when the app \
                    is on and working. Says what the app is doing rather than that it is "on", which \
                    the switch beside it already shows.
                    """
            )
        }
    }
}
