import AppKit
import Foundation
import Recognition

/// One line of a recording: a JSON object, keys sorted, its shape told apart by a key only it has.
/// Not `Reading`'s `Codable`, and never derived from it: a recording written today must still read
/// after the type moves. Times run from the file's own zero; a span cut from a recording is one.
enum Line {
    case trackpad(Trackpad)
    case report(Report)
    case mark(Mark)

    /// What every shape has: the instant it is about, and that it goes on the wire.
    protocol Written: Encodable {
        var instant: TimeInterval { get }

        func running(from origin: Instant) -> Self
    }

    var written: any Written {
        switch self {
        case let .trackpad(trackpad): trackpad
        case let .report(report): report
        case let .mark(mark): mark
        }
    }

    var at: Instant { Instant(written.instant) }

    /// This line as a file running from `origin` states it: the one place the stream's clock is
    /// left behind.
    func running(from origin: Instant) -> any Written {
        switch self {
        case let .trackpad(trackpad): trackpad.running(from: origin)
        case let .report(report): report.running(from: origin)
        case let .mark(mark): mark.running(from: origin)
        }
    }

    /// No shape may hold a `Date`: a recording's only wall clock is its filename.
    private static let decoder = JSONDecoder()

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    static func from(_ data: Data) throws -> Line {
        if let mark = try? decoder.decode(Mark.self, from: data) { return .mark(mark) }
        if let trackpad = try? decoder.decode(Trackpad.self, from: data) { return .trackpad(trackpad) }
        return .report(try decoder.decode(Report.self, from: data))
    }

    static func data(of written: any Written) throws -> Data { try encoder.encode(written) }

    // MARK: - The shapes

    /// One trackpad's size in millimetres, stated again at the top of every file so each reads
    /// alone.
    struct Trackpad: Codable, Written {
        var instant: TimeInterval { at }

        func running(from origin: Instant) -> Self {
            Self(
                at: Line.instant(at, from: origin), height: height,
                trackpad: trackpad, width: width
            )
        }

        let at: TimeInterval
        let height: Double
        let trackpad: Int
        let width: Double
    }

    /// One report: every touch on one trackpad at one instant. The engine reads a contact on a
    /// trackpad a report does not mention as unmentioned, not lifted.
    struct Report: Codable, Written {
        var instant: TimeInterval { at }

        func running(from origin: Instant) -> Self {
            Self(at: Line.instant(at, from: origin), trackpad: trackpad, touches: touches)
        }

        struct Touch: Codable {
            /// The stream's own identity, numbered; never the engine's contact or touch number, or
            /// the file could not replay through an engine that reads it differently.
            let identity: Int
            let phase: String
            let x: Double
            let y: Double
        }

        let at: TimeInterval
        /// Which trackpad reported them; a touch with no device is under the sensor's stand-in.
        let trackpad: Int
        let touches: [Touch]
    }

    /// One bookmark. `after`, `reason`, `fingers`, `taps` and `direction` are each written only by
    /// the mark that has one, so a line says exactly what its kind carries.
    struct Mark: Codable, Written {
        var instant: TimeInterval { at }

        func running(from origin: Instant) -> Self {
            Self(
                at: Line.instant(at, from: origin), mark: mark, after: after, reason: reason,
                fingers: fingers, taps: taps, direction: direction
            )
        }

        let at: TimeInterval
        let mark: String
        /// Seconds from the report `at` names to the mark, on the app's clock, to the millisecond.
        let after: TimeInterval?
        let reason: String?
        let fingers: Int?
        let taps: Int?
        let direction: String?
    }

    // MARK: - What the wire keeps, and to what precision

    /// A normalised position, rounded past what the stream's `Float` resolves.
    static func position(_ value: Double) -> Double {
        (value * 100_000).rounded() / 100_000
    }

    /// The instant a file running from `origin` states for `at`, rounded to the nanosecond, where
    /// the stream's clock stops.
    static func instant(_ at: TimeInterval, from origin: Instant) -> TimeInterval {
        ((Instant(at) - origin) * 1_000_000_000).rounded() / 1_000_000_000
    }

    /// A trackpad dimension in millimetres, to a hundredth, dropping the conversion's noise.
    static func millimetres(_ value: Double) -> Double {
        (value * 100).rounded() / 100
    }

    // MARK: - Between the wire and a phase

    /// The five phases the stream reports, in the words the wire spells them: a copy of
    /// `NSTouch.Phase`'s cases rather than its raw values, since AppKit may renumber them.
    private static let words: [(word: String, phase: NSTouch.Phase)] = [
        ("began", .began), ("moved", .moved), ("stationary", .stationary),
        ("ended", .ended), ("cancelled", .cancelled),
    ]

    /// The word for a phase, or `raw-<value>` for a combination: the phase is an option set, and
    /// rounding to the nearest one would lose what the stream said.
    static func word(for phase: NSTouch.Phase) -> String {
        words.first { $0.phase == phase }?.word ?? "raw-\(phase.rawValue)"
    }

    static func phase(from word: String) -> NSTouch.Phase? {
        if let known = words.first(where: { $0.word == word })?.phase { return known }
        guard word.hasPrefix("raw-"), let raw = UInt(word.dropFirst(4)) else { return nil }
        return NSTouch.Phase(rawValue: raw)
    }
}
