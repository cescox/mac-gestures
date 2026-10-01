import Foundation
import Recognition

@testable import Recordings

/// A directory the test owns and throws away, so no suite touches the app's own recording.
struct Scratch {
    let directory: URL

    init() {
        directory = URL(filePath: NSTemporaryDirectory())
            .appending(path: "recording-tests-\(UUID().uuidString)")
    }

    func files() -> [URL] {
        let found = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: nil
        )) ?? []
        return found.filter { $0.pathExtension == "jsonl" }.sorted { $0.path < $1.path }
    }

    /// A line that will not decode is left out and counted: what an interrupted recording's last
    /// line looks like.
    func lines() -> (read: [Line], unreadable: Int) {
        var read: [Line] = []
        var unreadable = 0
        for file in files() {
            let one = lines(of: file)
            read += one.read
            unreadable += one.unreadable
        }
        return (read, unreadable)
    }

    func lines(of file: URL) -> (read: [Line], unreadable: Int) {
        var read: [Line] = []
        var unreadable = 0
        let text = (try? String(contentsOf: file, encoding: .utf8)) ?? ""
        for line in text.split(separator: "\n") {
            if let parsed = try? Line.from(Data(line.utf8)) {
                read.append(parsed)
            } else {
                unreadable += 1
            }
        }
        return (read, unreadable)
    }

    var trackpads: [Line.Trackpad] { lines().read.compactMap { if case let .trackpad(t) = $0 { t } else { nil } } }
    var reports: [Line.Report] { lines().read.compactMap { if case let .report(r) = $0 { r } else { nil } } }
    var marks: [Line.Mark] { lines().read.compactMap { if case let .mark(m) = $0 { m } else { nil } } }

    func events() throws -> [Recording.Reader.Event] {
        try files().flatMap { try Recording.Reader.events(of: $0) }
    }

    /// Named as though opened `days` ago, holding `bytes`; pruning reads the name and the size, so
    /// neither has to be real.
    func write(aged days: Int, bytes: Int) {
        let opened = Date(timeIntervalSinceNow: -Double(days) * 24 * 60 * 60)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? Data(repeating: 0x2E, count: bytes)
            .write(to: directory.appending(path: Recording.name(openedAt: opened)))
    }

    func remove() {
        try? FileManager.default.removeItem(at: directory)
    }
}
