import AppKit
import ApplicationServices
import Clocks
import Foundation
import Observation

/// Whether macOS allows the app, and what a person is told while it does not. A process reads
/// honestly once and has its ask answered once, so after launch both go through `Tool`. Never read
/// `CGPreflightPostEventAccess`: it repeats its first answer for ever.
@MainActor
@Observable
final class Permission {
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

    /// How often a refusal is read again, while not allowed.
    private static let readsEvery: TimeInterval = 3

    private let read: () async -> Bool?
    private let openThePane: @MainActor () async -> Void
    private let askMacOS: @MainActor () async -> Void
    private let clock: Scheduling

    /// Takes the launch answer and watches nothing: `readAgain()` is the caller's to make once the
    /// graph that reacts to a grant exists. `read` answers nil when it could not read at all.
    init(
        isAllowed: Bool,
        read: @escaping () async -> Bool?,
        openThePane: @escaping @MainActor () async -> Void,
        askMacOS: @escaping @MainActor () async -> Void,
        clock: Scheduling
    ) {
        self.isAllowed = isAllowed
        self.read = read
        self.openThePane = openThePane
        self.askMacOS = askMacOS
        self.clock = clock
    }

    /// The permission as the app holds it. A debug build can be told to answer no on every read: a
    /// refusal a later read contradicted would clear itself.
    static func live() -> Permission {
        let refused = refusesEverything
        return Permission(
            isAllowed: refused ? false : readTheSystem(),
            read: {
                if refused { return false }
                return await Tool.read()
            },
            openThePane: { await SystemSettings.open(SystemSettings.accessibility) },
            askMacOS: { await Tool.ask() },
            clock: RunLoopClock()
        )
    }

    /// Reads again, and moves only `isAllowed`. A read that could not be made leaves everything as
    /// it was, clock included.
    func readAgain() async {
        guard let answer = await read() else { return }
        if answer != isAllowed { isAllowed = answer }

        if answer {
            clock.cancel()
        } else {
            clock.schedule(in: Self.readsEvery, repeats: true) { [weak self] in
                Task { await self?.readAgain() }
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
    func ask() {
        Task {
            await openThePane()
            await askMacOS()
        }
    }
}

extension Permission {
    /// Runs `PermissionTool`, the small program beside the app's executable, which reads or asks
    /// in a process of its own and answers with its exit status. macOS credits it to the app.
    enum Tool {
        static let executable = Bundle.main.url(forAuxiliaryExecutable: "PermissionTool")

        /// What macOS would tell a process that has just started, off the main thread. Nil when the
        /// tool could not run or died before answering, which is not an answer: the caller keeps
        /// what it last knew.
        static func read(executable: URL? = executable) async -> Bool? {
            guard let status = await run(executable, arguments: []) else { return nil }
            return status == 0
        }

        /// Asks macOS to list the app and show its dialog, returning once the tool has gone. Only
        /// an ask while the app is not listed raises anything.
        static func ask(executable: URL? = executable) async {
            _ = await run(executable, arguments: ["--ask"])
        }

        /// The exit status, or nil when the tool could not start or did not exit by itself.
        private static func run(_ executable: URL?, arguments: [String]) async -> Int32? {
            guard let executable else { return nil }
            return await Task.detached {
                let tool = Process()
                tool.executableURL = executable
                tool.arguments = arguments
                do {
                    try tool.run()
                } catch {
                    return nil
                }
                tool.waitUntilExit()
                guard tool.terminationReason == .exit else { return nil }
                return tool.terminationStatus
            }.value
        }
    }
}
