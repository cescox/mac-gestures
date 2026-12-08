import Clocks
import Foundation
import Testing

/// The one permission the app needs, which a process reads honestly once and never again.
/// Nothing here reads the real system: every read and ask goes through a seam a test controls.
@MainActor
@Suite struct PermissionTests {
    /// The fresh process, as a value a test can set; `nil` is one that could not be run.
    private final class Answers {
        var next: Bool?
        private(set) var reads = 0

        init(_ next: Bool?) { self.next = next }

        func read() -> Bool? {
            reads += 1
            return next
        }
    }

    private func permission(
        allowed: Bool
    ) -> (permission: Permission, answers: Answers, clock: HandWoundClock) {
        let answers = Answers(allowed)
        let clock = HandWoundClock()
        let permission = Permission(
            isAllowed: allowed, read: { answers.read() }, openThePane: {}, askMacOS: {},
            clock: clock)
        return (permission, answers, clock)
    }

    // MARK: - Reading

    /// Answers straight away, without reading again: the launch read is the caller's to take.
    /// Watches nothing yet, so no timer reaches the run loop and no process is spawned.
    @Test func constructingOneAnswersAtOnceAndReadsNothing() {
        let (permission, answers, clock) = permission(allowed: true)

        #expect(permission.isAllowed)
        #expect(answers.reads == 0)
        #expect(clock.seconds == nil)
    }

    /// Nobody comes back to say they granted it; they move a switch in System Settings.
    @Test func aRefusalIsReadAgainOnAClock() async {
        let (permission, _, clock) = permission(allowed: false)

        await permission.readAgain()

        #expect(clock.seconds != nil)
    }

    /// A revoke is drawn by the places that report it rather than acted on.
    @Test func aHeldPermissionIsNotWatched() async {
        let (permission, _, clock) = permission(allowed: true)

        await permission.readAgain()

        #expect(clock.seconds == nil)
    }

    /// A tap created before the grant sees only the app's own window, so the arrival must reach
    /// whoever watches for it.
    @Test func aGrantThatArrivesIsHeard() async {
        let (permission, answers, clock) = permission(allowed: false)
        await permission.readAgain()

        answers.next = true
        await clock.fire()

        #expect(permission.isAllowed)
    }

    /// Onboarding's permission step waits from an ask until the ask is over.
    @Test func anAskWaitsUntilItIsSetAside() {
        let (permission, _, _) = permission(allowed: false)
        #expect(!permission.isWaiting)

        permission.ask()
        #expect(permission.isWaiting)

        permission.stopWaiting()
        #expect(!permission.isWaiting)
    }

    /// Given, nothing is left to wait for, wherever the ask came from.
    @Test func theGrantEndsTheWait() async {
        let (permission, answers, _) = permission(allowed: false)
        permission.ask()

        answers.next = true
        await permission.readAgain()

        #expect(!permission.isWaiting)
    }

    @Test func readingStopsOnceTheAnswerIsYes() async {
        let (permission, answers, clock) = permission(allowed: false)
        await permission.readAgain()

        answers.next = true
        await clock.fire()

        #expect(clock.seconds == nil)
    }

    /// A process that could not be run is not an answer: acting on it would change the app's belief
    /// on a failure to read rather than on macOS.
    @Test func aReadThatCouldNotBeMadeLeavesTheAnswerAndTheClockAsTheyWere() async {
        let (permission, answers, clock) = permission(allowed: false)
        await permission.readAgain()

        answers.next = nil
        await clock.fire()

        #expect(!permission.isAllowed)
        #expect(clock.seconds != nil)
    }

    // MARK: - The remedy

    /// Only the ask can put the app in the Accessibility list, and only the pane is certain to
    /// appear, so a press does both. The pane comes first so macOS's dialog lands on top of it.
    @Test func pressingTheRemedyOpensThePaneAndThenAsksMacOS() async {
        let happened = Happened()
        let permission = Permission(
            isAllowed: false, read: { false },
            openThePane: { happened.steps.append("opened") },
            askMacOS: { happened.steps.append("asked") },
            clock: HandWoundClock())

        permission.ask()

        #expect(await eventually { happened.steps == ["opened", "asked"] })
    }

    /// A dialog drawn before System Settings has its window up lands behind it.
    @Test func theAskWaitsUntilThePaneIsOnScreen() async {
        let happened = Happened()
        let onScreen = Gate()
        let permission = Permission(
            isAllowed: false, read: { false },
            openThePane: {
                happened.steps.append("opened")
                await onScreen.wait()
            },
            askMacOS: { happened.steps.append("asked") },
            clock: HandWoundClock())

        permission.ask()
        await waitForTheNextTurns()
        #expect(happened.steps == ["opened"], "macOS was asked before the pane was on screen")

        onScreen.open()
        #expect(await eventually { happened.steps == ["opened", "asked"] })
    }

    // MARK: - The tool, run for real

    // Which answer comes back for the app is the UI suite's to see: only a child of the sandboxed
    // app is answered for it.

    @Test func anExitStatusOfZeroIsAYes() async {
        #expect(await Permission.Tool.read(executable: URL(fileURLWithPath: "/usr/bin/true")) == true)
    }

    @Test func anyOtherStatusIsANo() async {
        #expect(await Permission.Tool.read(executable: URL(fileURLWithPath: "/usr/bin/false")) == false)
    }

    /// Nothing has been learned, so the caller keeps its last answer.
    @Test func aReadThatCannotRunAnswersNothing() async {
        #expect(await Permission.Tool.read(executable: URL(fileURLWithPath: "/no/such/tool")) == nil)
    }

    /// The app's own tool, run from outside the app's sandbox: it has no sandbox to inherit, and
    /// macOS kills it as it starts. A read that died has learned nothing either.
    @Test func aReadThatDiesAnswersNothing() async throws {
        let app = try #require(
            ProcessInfo.processInfo.environment["APP_UNDER_TEST"], "no app given: run ./scripts/test.sh")
        let tool = URL(fileURLWithPath: app).appending(path: "Contents/MacOS/PermissionTool")

        #expect(await Permission.Tool.read(executable: tool) == nil)
    }

    /// Asking is a flag on the same tool, and the call returns only once the tool has asked and
    /// gone, so the reads that follow it come after the ask.
    @Test func anAskRunsTheToolToAskAndWaitsForIt() async throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let script = folder.appending(path: "tool")
        let record = folder.appending(path: "arguments")
        try "#!/bin/sh\nsleep 0.2\necho \"$@\" > '\(record.path)'\n"
            .write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: script.path)

        await Permission.Tool.ask(executable: script)

        #expect(try String(contentsOf: record, encoding: .utf8) == "--ask\n")
    }

    /// What the remedy did, in order. A reference box, because the permission holds the closures.
    private final class Happened {
        var steps: [String] = []
    }

    /// A pane that is not on screen until the test says it is.
    @MainActor private final class Gate {
        private var waiting: [CheckedContinuation<Void, Never>] = []
        private var isOpen = false

        func wait() async {
            guard !isOpen else { return }
            await withCheckedContinuation { waiting.append($0) }
        }

        func open() {
            isOpen = true
            waiting.forEach { $0.resume() }
            waiting.removeAll()
        }
    }
}
