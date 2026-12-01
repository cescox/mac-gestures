import ApplicationServices
import Foundation

// Answers with its exit status whether macOS lets the app use Accessibility. The app runs it as a
// child: a process reads the permission honestly only at launch, and macOS credits a child's
// question to the app that started it.
exit(AXIsProcessTrusted() ? 0 : 1)
