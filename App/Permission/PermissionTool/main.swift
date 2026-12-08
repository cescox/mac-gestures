import ApplicationServices
import Foundation

// Answers with its exit status what macOS says about the permission, a `PermissionAnswer`, or with
// `--ask` asks for it. The app runs it as a child: a process reads the permission honestly only at
// launch and has its ask answered only once, and macOS credits a child's question to the app.
if CommandLine.arguments.contains("--ask") {
    exit(CGRequestPostEventAccess() ? 0 : 1)
}
exit(PermissionAnswer.read().rawValue)
