import AppKit
import ApplicationServices
import Clocks
import CoreGraphics
import Foundation
import Observation

/// The one permission the app asks for: whether macOS trusts this process.
///
/// A process reads it honestly only once, at launch; afterwards the answer is fixed, so later reads
/// go to `ask`, answered from a fresh child. Never read `CGPreflightPostEventAccess`: it repeats.
@MainActor
@Observable
final class AccessibilityPermission {
    private(set) var isTrusted: Bool

    /// macOS's answer, honest only in a process that has just started.
    nonisolated static func readTheSystem() -> Bool { AXIsProcessTrusted() }

    #if DEBUG
    /// Makes a debug build answer no to every permission question, since a test cannot revoke a
    /// real grant.
    static let refusalVariable = "REFUSE_ACCESSIBILITY"
    #endif

    /// How often a refusal is asked about again, while not allowed.
    private static let asksEvery: TimeInterval = 3

    private let ask: () async -> Bool?
    private let clock: Scheduling

    /// Told when the permission arrives. Set after construction: `Listening` asks this object, so
    /// it is built after it and cannot be named here; `Assembly` closes the loop.
    var whenGranted: @MainActor () -> Void = {}

    /// Takes the launch answer and watches nothing: `askAgain()` is the caller's to make once the
    /// graph that reacts to a grant exists. `ask` answers nil when it could not ask at all.
    init(isTrusted: Bool, ask: @escaping () async -> Bool?, clock: Scheduling) {
        self.isTrusted = isTrusted
        self.ask = ask
        self.clock = clock
    }

    /// Asks again, whenever a person could be seeing the answer and whenever the clock comes round.
    /// Announces only the arrival. An ask that could not be made leaves everything as it was, clock
    /// included.
    func askAgain() async {
        guard let answer = await ask() else { return }
        if answer != isTrusted {
            isTrusted = answer
            if answer { whenGranted() }
        }

        if answer {
            clock.cancel()
        } else {
            clock.schedule(in: Self.asksEvery, repeats: true) { [weak self] in
                Task { await self?.askAgain() }
            }
        }
    }

    /// Whether the missing permission is stopping anything now. `isTrusted` is the other question,
    /// asked by the banner: somebody who turned the app off is owed no report.
    func isDenied(whileOn listening: Listening) -> Bool {
        listening.isOn && !isTrusted
    }

    /// What is wrong, in a person's words: the status menu, its icon and every page's banner show
    /// it.
    static var trouble: String {
        String(
            localized: "\(Bundle.main.name) can't see your trackpad",
            comment: """
                Shown while macOS is not allowing the app to watch the trackpad — in the status-bar \
                menu, spoken as the menu bar icon's description, and as the banner across the \
                settings window. True whether the app has never been allowed or was allowed and \
                then turned off, so it says nothing about what the app can still do. %@ is the app's name.
                """
        )
    }

    static var remedy: String {
        String(
            localized: "Allow Accessibility…",
            comment: """
                The button beside that line in the status-bar menu and the banner, and the default \
                button on the sheet that asks for the permission. Named as System Settings names \
                the permission, so it can be found there. The ellipsis is honest: pressing it \
                raises the system's own dialog and opens System Settings.
                """
        )
    }

    /// What pressing the button does: asks macOS and opens the pane, so a button never does
    /// nothing. The app never creates a tap to ask: that raises the Input Monitoring prompt.
    static func allow(
        asking ask: () -> Void = { AccessibilityPermission.request() },
        openingThePane open: (URL) -> Void = { _ = NSWorkspace.shared.open($0) }
    ) {
        ask()
        open(pane)
    }

    /// Returns without waiting: the dialog is the system's, and the answer arrives later through a
    /// child.
    private static func request() {
        _ = CGRequestPostEventAccess()
    }

    /// The legacy preference-pane identifier, which macOS keeps wired to the modern pane and which
    /// holds back to the oldest macOS the app runs on. Force-unwrapped: a typo fails on the first
    /// press.
    private static let pane = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )!
}
