import Foundation
import Recognition
import Trackpads

/// The one question this process cannot answer after its first ask, put to a child of itself: TCC
/// answers a child that has never asked for the app, so a grant or revoke shows in the next child.
/// The flag is spelled once, for both halves: a second spelling would be a child that starts the
/// app.
enum InputMonitoringChild {
    /// What the parent passes and the child looks for.
    static let flag = "--input-monitoring"

    /// In the child: answers with the exit status and never returns. Called as the first statement
    /// of `MainApp.init()`, before any scene exists, since a child that reached the scene would put
    /// up a second menu bar item.
    static func answerIfAsked() {
        guard CommandLine.arguments.contains(flag) else { return }
        exit(InputMonitoring.askTheSystem() ? 0 : 1)
    }

    /// Nil when the child could not be run at all, which is not an answer: the caller keeps
    /// whatever it last knew rather than reporting a permission taken away.
    static func ask(executable: URL = Bundle.main.executableURL!) async -> Bool? {
        await Task.detached {
            let child = Process()
            child.executableURL = executable
            child.arguments = [flag]
            do {
                try child.run()
            } catch {
                return nil
            }
            child.waitUntilExit()
            return child.terminationStatus == 0
        }.value
    }
}
