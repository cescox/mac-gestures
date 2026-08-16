import CryptoKit
import Foundation
import Frames

/// One run's frames, exactly as the stream delivered them.
///
/// A name states what the hand did, never what anyone concluded: the protocol (`3f-2t` is three
/// fingers, two taps), the pad's size if not built-in, then each fact a clean run would not have.
public struct Recording: Sendable {
    public let name: String
    public let url: URL

    /// The file, decoded at most once. See `Parsed`.
    private let parsed = Parsed()

    public init(at url: URL) {
        self.url = url
        name = url.deletingPathExtension().lastPathComponent
    }

    /// Every recording that travels with this target, in name order.
    ///
    /// Enumerated from the bundle, never listed, so a file arriving unnamed by any test fails the
    /// suite.
    public static let all: [Recording] = (
        Bundle.module.urls(forResourcesWithExtension: "jsonl", subdirectory: "Resources") ?? []
    )
    .map(Recording.init(at:))
    .sorted { $0.name < $1.name }

    public static func named(_ name: String) -> Recording? {
        all.first { $0.name == name }
    }

    /// Every piece cut out of the recording called `parent`, read from the declarations: a
    /// hand-kept list could leave a sweep quietly short of its population.
    public static func cut(from parent: String) throws -> [Recording] {
        try all.filter { try $0.declaration()?.cut?.parent == parent }
    }

    public func frames() throws -> [Frame] {
        let contents = try read()
        return try contents.frames.map {
            guard let size = contents.sizes[$0.trackpad] else {
                throw UndeclaredTrackpad(recording: name, trackpad: $0.trackpad)
            }
            return $0.frame(on: size)
        }
    }

    /// What the machine attested, or nil for a recording made before anything declared itself.
    public func declaration() throws -> Declaration? {
        try read().declaration
    }

    /// What the recording claims the hand did. Empty for a file that declares nothing.
    public func claims() throws -> [Claim] {
        try read().declaration?.claims ?? []
    }

    /// How many of its contacts the system reported as resting.
    ///
    /// Nil and zero differ: zero is a recording that carried the flag and never saw it set; nil
    /// could not have seen it, because the product does not read the flag.
    public func systemRestingContacts() throws -> Int? {
        let contacts = try read().frames.flatMap(\.contacts)
        guard contacts.contains(where: { $0.systemResting != nil }) else { return nil }
        return contacts.count { $0.systemResting == true }
    }

    /// Every line of the file, exactly as written: cutting copies lines rather than re-encoding
    /// them.
    public func linesAsWritten() throws -> [String] {
        try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map(String.init)
    }

    public func sha256() throws -> String {
        let digest = SHA256.hash(data: try Data(contentsOf: url))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func read() throws -> Contents {
        try parsed.contents { try decode() }
    }

    private func decode() throws -> Contents {
        var contents = Contents()
        for (number, line) in try String(contentsOf: url, encoding: .utf8)
            .split(separator: "\n").enumerated()
        {
            do {
                switch try Format.line(from: Data(line.utf8)) {
                case let .frame(frame):
                    contents.frames.append(frame)
                case let .declaration(declared):
                    contents.declaration = declared.declaration
                    for trackpad in declared.trackpads {
                        contents.sizes[trackpad.number] = Size(
                            millimetresWide: trackpad.width, high: trackpad.height
                        )
                    }
                }
            } catch {
                throw UnreadableLine(recording: name, number: number + 1, cause: error)
            }
        }
        return contents
    }

    private struct Contents {
        var declaration: Declaration?
        var frames: [Format.Written] = []
        /// Keyed on the trackpad's number: the declaration is the one place a size is stated, so a
        /// file missing its last line has frames it cannot put in millimetres.
        var sizes: [Int: Size] = [:]
    }

    /// One recording's decode, held for as long as the value that asked for it.
    ///
    /// Every question needs the whole file, so it is decoded once and shared by copies. That is
    /// safe only because a recording is never written over. A failed decode is not held.
    private final class Parsed: @unchecked Sendable {
        private let lock = NSLock()
        private var contents: Contents?

        func contents(decoding decode: () throws -> Contents) rethrows -> Contents {
            lock.lock()
            defer { lock.unlock() }
            if let contents { return contents }
            let decoded = try decode()
            contents = decoded
            return decoded
        }
    }
}

/// A line that would not decode, named by its number: `JSONDecoder` names a key, never a line.
public struct UnreadableLine: Error, CustomStringConvertible {
    public let recording: String
    public let number: Int
    public let cause: Error

    public var description: String { "\(recording).jsonl line \(number): \(cause)" }
}

/// Frames from a trackpad nothing declared, which is what a recording truncated before its last
/// line looks like. The frames are undamaged; only the size line is missing.
public struct UndeclaredTrackpad: Error, CustomStringConvertible {
    public let recording: String
    public let trackpad: Int

    public var description: String {
        "\(recording).jsonl has frames from trackpad #\(trackpad) and no declaration of its size"
    }
}
