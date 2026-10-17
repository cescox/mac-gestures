import Foundation
import Testing

/// What `onEveryChange` promises beyond running the body: watching does not keep the watcher alive.
@MainActor @Suite struct OnEveryChangeTests {
    @Observable @MainActor final class Switch { var isOn = false }

    @MainActor final class Watcher {
        let subject: Switch
        var saw: [Bool] = []
        init(_ subject: Switch) {
            self.subject = subject
            onEveryChange(self) { $0.saw.append($0.subject.isOn) }
        }
    }

    @Test func theBodyRunsImmediately() {
        #expect(Watcher(Switch()).saw == [false])
    }

    @Test func theBodyRunsAgainOnEveryChange() async throws {
        let subject = Switch()
        let watcher = Watcher(subject)

        subject.isOn = true
        await waitForTheNextTurns()
        subject.isOn = false
        await waitForTheNextTurns()

        #expect(watcher.saw == [false, true, false])
    }

    /// The subject outlives the watcher; a handler holding its owner would pin it forever.
    @Test func watchingSomethingLongerLivedDoesNotKeepTheWatcherAlive() {
        let subject = Switch()

        #expect(isFreed { Watcher(subject) })
    }

    @Test func aWatcherIsStillFreedAfterTheSubjectHasChanged() async throws {
        let subject = Switch()
        weak var made: Watcher?
        autoreleasepool {
            let watcher = Watcher(subject)
            made = watcher
        }
        subject.isOn = true
        await waitForTheNextTurns()

        #expect(made == nil)
    }
}
