import AppKit
import Foundation
import Recognition
import Trackpads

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

    /// The readings a report holds, back as the sensor would have read them.
    ///
    /// The identity is a stand-in object: equal by value is all the sensor asks of one.
    func readings(of report: Line.Report) -> [Reading] {
        let sizes = Dictionary(
            trackpads.map { ($0.trackpad, Size(millimetresWide: $0.width, high: $0.height)) },
            uniquingKeysWith: { first, _ in first }
        )
        return report.touches.compactMap { touch -> Reading? in
            guard let phase = Line.phase(from: touch.phase),
                  let size = sizes[report.trackpad]
            else { return nil }
            return Reading(
                identity: NSNumber(value: touch.identity),
                device: NSNumber(value: report.trackpad),
                position: Point(x: touch.x, y: touch.y),
                phase: phase,
                size: size
            )
        }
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

/// The reading half of the wire, here because nothing in the product reads a recording back.
extension Line {
    private static let decoder = JSONDecoder()

    static func from(_ data: Data) throws -> Line {
        if let mark = try? decoder.decode(Mark.self, from: data) { return .mark(mark) }
        if let trackpad = try? decoder.decode(Trackpad.self, from: data) { return .trackpad(trackpad) }
        return .report(try decoder.decode(Report.self, from: data))
    }

    /// The phase a word spells, `raw-<value>` included, or nil.
    static func phase(from word: String) -> NSTouch.Phase? {
        if let known = words.first(where: { $0.word == word })?.phase { return known }
        guard word.hasPrefix("raw-"), let raw = UInt(word.dropFirst(4)) else { return nil }
        return NSTouch.Phase(rawValue: raw)
    }
}
