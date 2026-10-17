import os
import Foundation

/// The person's own Shortcuts, as the picker offers them: read here, run through `Posting`.
enum ShortcutsLibrary {
    /// The command-line tool both reading the library and running a Shortcut go through.
    static let executable = "/usr/bin/shortcuts"

    /// The names in the library, or nil where it could not be read: read as empty, it would grey
    /// *Run Shortcut…* and call every bound Shortcut missing.
    static func names() -> [String]? {
        names(from: executable, arguments: ["list"], timeout: readTimeout)
    }

    /// The lines a command prints, or nil if it cannot be run, exits with an error, or is still
    /// going after `timeout` seconds, when it is stopped.
    static func names(
        from executable: String, arguments: [String], timeout: TimeInterval
    ) -> [String]? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        guard (try? process.run()) != nil else { return nil }
        let timedOut = OSAllocatedUnfairLock(initialState: false)
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
            guard process.isRunning else { return }
            timedOut.withLock { $0 = true }
            process.terminate()
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, !timedOut.withLock({ $0 }) else { return nil }

        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    /// Past any listing time, short of a wait anybody would sit through.
    private static let readTimeout: TimeInterval = 10
}
