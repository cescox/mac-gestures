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
    private(set) var answer: PermissionAnswer

    /// How a person gives the app the permission, which macOS 27.3 changed.
    enum Route {
        /// macOS lists the app once asked, and the person switches it on.
        case switchOn
        /// macOS lists nothing: the person adds the app with + under the list, then chooses to
        /// override system protections over macOS's default, which limits it to chosen apps.
        case addAndOverride

        static var current: Route {
            if #available(macOS 27.3, *) { return .addAndOverride }
            return .switchOn
        }
    }

    let route: Route

    /// Whether an ask is out: from `ask()` until the permission is given or `stopWaiting()`.
    private(set) var isWaiting = false

    /// How many reads have started, so one that ends after a later one is dropped.
    @ObservationIgnored private var reads = 0

    /// Whether the app can work: a permission limited to chosen apps is no permission for it.
    var isAllowed: Bool { answer == .allowed }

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

    private let read: () async -> PermissionAnswer?
    private let openThePane: @MainActor () async -> Void
    private let askMacOS: @MainActor () async -> Void
    private let clock: Scheduling

    /// Takes the launch answer and watches nothing: `readAgain()` is the caller's to make once the
    /// graph that reacts to a grant exists. `read` answers nil when it could not read at all.
    init(
        answer: PermissionAnswer,
        read: @escaping () async -> PermissionAnswer?,
        openThePane: @escaping @MainActor () async -> Void,
        askMacOS: @escaping @MainActor () async -> Void,
        clock: Scheduling,
        route: Route = .current
    ) {
        self.answer = answer
        self.route = route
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
            answer: refused ? .missing : PermissionAnswer.read(),
            read: {
                if refused { return .missing }
                return await Tool.read()
            },
            openThePane: { await SystemSettings.open(SystemSettings.accessibility) },
            askMacOS: { await Tool.ask() },
            clock: RunLoopClock()
        )
    }

    /// Reads again, and moves `answer`. A read that could not be made, or that a later read
    /// overtook, leaves everything as it was, clock included. A read that finds the app removed
    /// after Choose Apps also asks macOS again, which alone puts it back in the + menu.
    func readAgain() async {
        reads += 1
        let read = reads
        guard let answer = await self.read(), read == reads else { return }
        let was = self.answer
        if answer != was { self.answer = answer }
        // No pane to open first: the person is at the list, having just removed the app from it.
        if was == .chosenAppsOnly, answer == .missing { Task { await askMacOS() } }

        if isAllowed {
            isWaiting = false
            clock.cancel()
        } else {
            clock.schedule(in: Self.readsEvery, repeats: true) { [weak self] in
                Task { await self?.readAgain() }
            }
        }
    }

    /// Opens the pane, then asks macOS: asked while System Settings is still launching, the dialog
    /// ends up behind it. Never creates a tap to ask, which would raise the *Input Monitoring*
    /// prompt.
    func ask() {
        isWaiting = true
        Task {
            await openThePane()
            await askMacOS()
        }
    }

    /// The ask is over without the permission: set aside with Not Now or Back, or System
    /// Settings left behind.
    func stopWaiting() {
        isWaiting = false
    }
}

extension Permission {
    /// Runs `PermissionTool`, the small program beside the app's executable, which reads or asks
    /// in a process of its own and answers with its exit status. macOS credits it to the app.
    enum Tool {
        static let executable = Bundle.main.url(forAuxiliaryExecutable: "PermissionTool")

        /// What macOS would tell a process that has just started, off the main thread. Nil when the
        /// tool could not run, died before answering or gave a status it never gives, which is not
        /// an answer: the caller keeps what it last knew.
        static func read(executable: URL? = executable) async -> PermissionAnswer? {
            guard let status = await run(executable, arguments: []) else { return nil }
            return PermissionAnswer(rawValue: status)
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
