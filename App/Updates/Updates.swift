import Clocks
import Foundation
import Observation

/// How the app keeps itself up to date: one switch, and an update installed while nobody is using
/// the Mac. Asked once, at a first setup; until answered, here or on General, nothing is checked.
@MainActor
@Observable
final class Updates {
    private let updater: any Updater
    private let clock: Scheduling
    private let secondsIdle: @MainActor () -> TimeInterval
    private let isInUse: @MainActor () -> Bool

    /// Mirrors the updater's answer, which is not observable.
    private var answer: Bool?
    /// When the updater last looked for a new version, mirrored for the same reason.
    private(set) var lastCheck: Date?
    private var waitingInstall: (@MainActor () -> Void)?

    /// `secondsIdle` is how long since the person last touched any input; `isInUse` whether a
    /// window of the app is open.
    init(
        updater: any Updater, clock: Scheduling,
        secondsIdle: @escaping @MainActor () -> TimeInterval,
        isInUse: @escaping @MainActor () -> Bool
    ) {
        self.updater = updater
        self.clock = clock
        self.secondsIdle = secondsIdle
        self.isInUse = isInUse
        answer = updater.isAutomatic
        lastCheck = updater.lastCheck
        updater.whenReady = { [weak self] install in self?.wait(toRun: install) }
        updater.whenChecked = { [weak self, unowned updater] in
            self?.lastCheck = updater.lastCheck
        }
    }

    // MARK: - The switch

    /// Whether new versions install themselves. Off until the person answers. Switched off, it
    /// stops checking; an update already downloaded still installs.
    var isAutomatic: Bool {
        get { answer ?? false }
        set {
            answer = newValue
            updater.isAutomatic = newValue
        }
    }

    /// Whether the person has yet to answer, which a first setup's last step asks.
    var isChoiceOwed: Bool { answer == nil }

    /// Whether a check can start now, and could install what it finds.
    var canCheck: Bool { updater.canCheck && updater.canReplaceApp }

    func check() {
        updater.check()
    }

    /// Whether the app must move to Applications before any update can replace it.
    var needsMoving: Bool { !updater.canReplaceApp }

    // MARK: - Installing

    /// Long enough that an installation, which relaunches the app, never lands mid-gesture.
    static let idleBeforeInstalling: TimeInterval = 60
    private static let lookAgainAfter: TimeInterval = 60

    private func wait(toRun install: @escaping @MainActor () -> Void) {
        waitingInstall = install
        clock.schedule(in: Self.lookAgainAfter, repeats: true) { [weak self] in
            self?.installIfUnused()
        }
    }

    private func installIfUnused() {
        guard secondsIdle() >= Self.idleBeforeInstalling, !isInUse() else { return }
        let install = waitingInstall
        waitingInstall = nil
        clock.cancel()
        install?()
    }
}
