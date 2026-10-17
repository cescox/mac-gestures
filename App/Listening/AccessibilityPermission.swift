import AppKit
import ApplicationServices
import Clocks
import CoreGraphics
import Foundation
import Observation

/// Whether macOS allows this process, and what a person is told while it does not. Asked with
/// `CGRequestPostEventAccess`, which alone raises the dialog and lists the app. Never read
/// `CGPreflightPostEventAccess`: it repeats its first answer for the life of the process.
@MainActor
@Observable
final class AccessibilityPermission {
    private(set) var isAllowed: Bool

    /// macOS's answer, honest only in a process that has just started.
    nonisolated static func readTheSystem() -> Bool { AXIsProcessTrusted() }

    #if DEBUG
    /// Makes a debug build answer no to every permission question, since a test cannot revoke a
    /// real grant.
    static let refusalVariable = "REFUSE_ACCESSIBILITY"
    #endif

    /// Whether this launch answers no to every permission question, which only a debug build can.
    /// A property rather than a `false` written in place: a branch on a literal warns as dead code.
    private static var refusesEverything: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment[refusalVariable] != nil
        #else
        false
        #endif
    }

    /// How often a refusal is asked about again, while not allowed.
    private static let asksEvery: TimeInterval = 3

    private let ask: () async -> Bool?
    private let openThePane: @MainActor () async -> Void
    private let requestAccess: @MainActor () -> Void
    private let clock: Scheduling

    /// Takes the launch answer and watches nothing: `askAgain()` is the caller's to make once the
    /// graph that reacts to a grant exists. `ask` answers nil when it could not ask at all.
    init(
        isAllowed: Bool,
        ask: @escaping () async -> Bool?,
        openThePane: @escaping @MainActor () async -> Void,
        requestAccess: @escaping @MainActor () -> Void,
        clock: Scheduling
    ) {
        self.isAllowed = isAllowed
        self.ask = ask
        self.openThePane = openThePane
        self.requestAccess = requestAccess
        self.clock = clock
    }

    /// The permission as the app holds it. A debug build can be told to answer no on every read: a
    /// refusal a later read contradicted would clear itself.
    static func live() -> AccessibilityPermission {
        let refused = refusesEverything
        return AccessibilityPermission(
            isAllowed: refused ? false : readTheSystem(),
            ask: {
                if refused { return false }
                return await PermissionChecker.check()
            },
            openThePane: { await SystemSettings.open(SystemSettings.accessibility) },
            requestAccess: { _ = CGRequestPostEventAccess() },
            clock: RunLoopClock()
        )
    }

    /// Asks again, and moves only `isAllowed`. An ask that could not be made leaves everything as
    /// it was, clock included.
    func askAgain() async {
        guard let answer = await ask() else { return }
        if answer != isAllowed { isAllowed = answer }

        if answer {
            clock.cancel()
        } else {
            clock.schedule(in: Self.asksEvery, repeats: true) { [weak self] in
                Task { await self?.askAgain() }
            }
        }
    }

    /// What is wrong, in a person's words: the banner and onboarding's heading, not the status
    /// menu.
    static var trouble: String {
        String(
            localized: "\(Bundle.main.name) can't see your trackpad",
            comment: """
                Shown while macOS is not allowing the app to watch the trackpad — as the banner \
                across the settings window, and as the heading of onboarding's permission step on \
                any launch but the first. True whether the app has never been allowed or was allowed \
                and then turned off, so it says nothing about what the app can still do. %@ is the app's name.
                """
        )
    }

    /// Names no pane, because the pane's name depends on the macOS.
    static var remedy: String {
        String(
            localized: "Allow Access…",
            comment: """
                The button in the banner beside that line, and the status-bar menu item under \
                "Not seeing your trackpad". Names no System Settings pane on purpose: its name \
                differs between macOS versions. The ellipsis is honest: pressing it opens System \
                Settings and raises the system's own dialog.
                """
        )
    }

    /// Opens the pane, then asks macOS: asked while System Settings is still launching, the dialog
    /// ends up behind it. Never creates a tap to ask, which would raise the *Input Monitoring*
    /// prompt.
    func request() {
        Task {
            await openThePane()
            requestAccess()
        }
    }
}
