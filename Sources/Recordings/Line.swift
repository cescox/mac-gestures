import Foundation
import Recognition

/// One line of a recording: a JSON object, keys sorted, its shape told apart by a key only it has.
///
/// The file format, deliberately apart from `Touch`'s types so old recordings still read after a
/// rename; never derive it from them. Times run from the file's own zero, and a span cut out of a
/// recording is a recording. `Recording.events(of:)` is its only reader.
enum Line {
    case trackpad(Trackpad)
    case touches(Touches)
    case press(Press)
    case signal(Signal)
    case gestureEvent(GestureEvent)
    case mark(Mark)

    /// What every shape has: the instant it is about, settable to move it onto a file's clock.
    protocol Written: Encodable {
        var at: TimeInterval { get set }
    }

    var written: any Written {
        switch self {
        case let .trackpad(trackpad): trackpad
        case let .touches(touches): touches
        case let .press(press): press
        case let .signal(signal): signal
        case let .gestureEvent(gestureEvent): gestureEvent
        case let .mark(mark): mark
        }
    }

    var at: Instant { Instant(written.at) }

    /// This line as a file running from `origin` states it: the one place the stream's clock is
    /// left behind.
    func running(from origin: Instant) -> any Written {
        written.running(from: origin)
    }

    /// No shape may hold a `Date`: a recording's only wall clock is its filename.
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    static func data(of written: any Written) throws -> Data { try encoder.encode(written) }

    // MARK: - The shapes

    /// One trackpad's size in millimetres, stated again at the top of every file so each reads
    /// alone.
    struct Trackpad: Codable, Written {
        var at: TimeInterval
        let height: Double
        let trackpad: Int
        let width: Double
    }

    /// One report: every touch on one trackpad at one instant. The engine reads a contact on a
    /// trackpad a report does not mention as unmentioned, not lifted.
    struct Touches: Codable, Written {
        /// One touch, as the line writes it.
        struct Touch: Codable {
            /// The stream's own identity, numbered; never the engine's contact or touch number,
            /// or the file could not replay through an engine that reads it differently.
            let identity: Int
            let phase: String
            let x: Double
            let y: Double
        }

        var at: TimeInterval
        /// Which trackpad reported them; a touch with no device is under the sensor's stand-in.
        let trackpad: Int
        let touches: [Touch]

        /// Every touch this states, on a trackpad of that size.
        func touches(on size: Size) throws -> [Recognition.Touch] {
            try touches.map { try Recognition.Touch($0, on: trackpad, size: size) }
        }
    }

    /// The trackpad's button going down, written for every press, bound or not.
    struct Press: Codable, Written {
        var at: TimeInterval
        let button: Int
        let clicks: Int
        let flags: UInt64
        // Absent from older files.
        var pressure: Double? = nil
        var subtype: Int? = nil
        var sourceProcess: Int? = nil
        var sourceState: Int? = nil
        var sourceUserData: Int? = nil
    }

    /// An event that carries nothing but its instant, spelled by `signal(for:)`. Replayed, since
    /// each changes what the engine believes.
    struct Signal: Codable, Written {
        var at: TimeInterval
        let signal: String
    }

    /// A gesture event the engine reached, for a person to read; never replayed. Each optional
    /// field is written only by the event that has one. The word is not checked on reading.
    struct GestureEvent: Codable, Written {
        var at: TimeInterval
        let gesture: String
        var fingers: Int? = nil
        var taps: Int? = nil
        var direction: String? = nil
        var travel: Double? = nil
    }

    /// A moment somebody pointed at while recording. Always `marked`; anything else is refused.
    struct Mark: Codable, Written {
        var at: TimeInterval
        let mark: String
        /// Seconds from the report `at` names to the mark, on the app's clock, to the
        /// millisecond. Absent from older files.
        var after: TimeInterval? = nil

        /// A mark somebody made, landing on `time` and made `delay` after it.
        static func marked(at time: Instant, after delay: TimeInterval) -> Self {
            Self(at: time.value, mark: "marked", after: (delay * 1000).rounded() / 1000)
        }
    }

    // MARK: - What a line keeps, and to what precision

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

    // MARK: - Between a line and a phase

    /// The five phases the stream reports, spelled here so a renamed case cannot move the file.
    static let words: [(word: String, phase: Touch.Phase)] = [
        ("began", .began), ("moved", .moved), ("stationary", .stationary),
        ("ended", .ended), ("cancelled", .cancelled),
    ]

    /// The word for a phase, or `raw-<value>` for a combination: `Touch.Phase` is an option set,
    /// and rounding to the nearest phase would lose what the stream said.
    static func word(for phase: Touch.Phase) -> String {
        words.first { $0.phase == phase }?.word ?? "raw-\(phase.rawValue)"
    }

    /// The phase a word spells, or nil for any other, `raw-<value>` included.
    static func phase(from word: String) -> Touch.Phase? {
        words.first { $0.word == word }?.phase
    }

    // MARK: - Between a line and a signal

    /// A line's word for an event that carries only its instant, or nil. Spelled here, as
    /// `words` is, so a renamed case cannot move the file.
    static func signal(for event: TrackpadEvent) -> String? {
        switch event {
        case .released: "released"
        case .disconnected: "disconnected"
        case .gap: "gap"
        case .stopped: "stopped"
        case .touches, .pressed: nil
        }
    }

    /// The event a line's word spells, or nil: `signal(for:)` read backwards.
    static func event(fromSignal signal: String) -> TrackpadEvent? {
        switch signal {
        case "released": .released
        case "disconnected": .disconnected
        case "gap": .gap
        case "stopped": .stopped
        default: nil
        }
    }

    // MARK: - Reading a line

    /// One line of a file, as the shape its distinguishing key names.
    static func from(_ data: Data) throws -> Line {
        try decoder.decode(Read.self, from: data).line
    }

    private static let decoder = JSONDecoder()

    /// A line read off the file. Exactly one distinguishing key, never the first that fits, or a
    /// line with two would read as whichever came first.
    private struct Read: Decodable {
        let line: Line

        enum Key: String, CodingKey, CaseIterable {
            case mark, width, touches, button, signal, gesture
        }

        init(from decoder: any Decoder) throws {
            let keys = try decoder.container(keyedBy: Key.self)
            let present = Key.allCases.filter(keys.contains)
            guard let key = present.first, present.count == 1 else {
                let names = Key.allCases.map(\.rawValue).joined(separator: ", ")
                let reason = present.isEmpty
                    ? "none of the keys \(names)"
                    : "both the keys \(present.map(\.rawValue).joined(separator: " and "))"
                throw DecodingError.dataCorrupted(
                    DecodingError.Context(codingPath: [], debugDescription: reason)
                )
            }
            switch key {
            case .mark: line = .mark(try Self.mark(from: decoder))
            case .width: line = .trackpad(try Trackpad(from: decoder))
            case .touches: line = .touches(try Touches(from: decoder))
            case .button: line = .press(try Press(from: decoder))
            case .signal: line = .signal(try Signal(from: decoder))
            case .gesture: line = .gestureEvent(try GestureEvent(from: decoder))
            }
        }

        private static func mark(from decoder: any Decoder) throws -> Mark {
            let mark = try Mark(from: decoder)
            guard mark.mark == "marked" else {
                throw DecodingError.dataCorrupted(DecodingError.Context(
                    codingPath: [Key.mark],
                    debugDescription: "a mark says \"marked\", not \"\(mark.mark)\": "
                        + "what the engine concluded is a \"gesture\" line"
                ))
            }
            return mark
        }
    }
}

extension Line.Written {
    func running(from origin: Instant) -> Self {
        var moved = self
        moved.at = Line.instant(at, from: origin)
        return moved
    }
}

// MARK: - Between a shape and what it states

// Initialisers in extensions, so each shape keeps its memberwise one.

extension Line {
    /// The line for an event other than a report; `Recording` writes reports itself.
    init?(_ said: TrackpadEvent, at time: Instant) {
        if case let .pressed(press) = said {
            self = .press(Line.Press(press, at: time))
        } else if let signal = Line.Signal(said, at: time) {
            self = .signal(signal)
        } else {
            return nil
        }
    }
}

extension Line.Trackpad {
    init(_ size: Size, trackpad: Int, at time: Instant) {
        self.init(
            at: time.value, height: Line.millimetres(size.height), trackpad: trackpad,
            width: Line.millimetres(size.width)
        )
    }
}

extension Size {
    init(_ line: Line.Trackpad) {
        self.init(millimetresWide: line.width, high: line.height)
    }
}

extension Line.Touches.Touch {
    init(_ touch: Recognition.Touch, identity: Int) {
        self.init(
            identity: identity, phase: Line.word(for: touch.phase),
            x: Line.position(touch.point.x), y: Line.position(touch.point.y)
        )
    }
}

extension Touch {
    /// The touch a line states. Throws for an unknown phase, and for a position outside the unit
    /// square: a file in millimetres or points would otherwise score silently wrong.
    init(_ line: Line.Touches.Touch, on trackpad: Int, size: Size) throws {
        guard let phase = Line.phase(from: line.phase) else {
            throw Recording.Unreadable.unknownPhase(line.phase)
        }
        guard (0 ... 1).contains(line.x), (0 ... 1).contains(line.y) else {
            throw Recording.Unreadable.positionNotNormalised(x: line.x, y: line.y)
        }
        self.init(
            identity: line.identity, trackpad: trackpad, point: Point(x: line.x, y: line.y),
            phase: phase, size: size
        )
    }
}

extension Line.Press {
    init(_ press: Recognition.Press, at time: Instant) {
        self.init(
            at: time.value, button: press.button, clicks: press.clicks, flags: press.flags,
            pressure: press.pressure, subtype: press.subtype, sourceProcess: press.sourceProcess,
            sourceState: press.sourceState, sourceUserData: press.sourceUserData)
    }
}

extension Press {
    init(_ line: Line.Press) {
        self.init(
            button: line.button, clicks: line.clicks, flags: line.flags, pressure: line.pressure,
            subtype: line.subtype, sourceProcess: line.sourceProcess,
            sourceState: line.sourceState, sourceUserData: line.sourceUserData)
    }
}

extension Line.Signal {
    init?(_ event: TrackpadEvent, at time: Instant) {
        guard let signal = Line.signal(for: event) else { return nil }
        self.init(at: time.value, signal: signal)
    }
}

extension TrackpadEvent {
    init(_ line: Line.Signal) throws {
        guard let said = Line.event(fromSignal: line.signal) else {
            throw Recording.Unreadable.unknownSignal(line.signal)
        }
        self = said
    }
}

extension Line.GestureEvent {
    /// The line for what the engine concluded, or nil for `moved`, whose contacts are already on
    /// disk, and `clicked`, written as `fired`. Spelled here so a rename cannot move the words.
    init?(_ event: Recognition.GestureEvent) {
        switch event {
        case let .tapped(tap, at):
            self.init(at: at.value, gesture: "tapped", fingers: tap.fingers)
        case let .strayed(stroke, at):
            // To the tenth of a millimetre.
            self.init(at: at.value, gesture: "strayed", travel: (stroke.travel.value * 10).rounded() / 10)
        case let .fired(gesture, at):
            switch gesture.kind {
            case .click, .move:
                // A move is never `fired`; it is `began` and `ended`. Covered for exhaustiveness.
                self.init(at: at.value, gesture: "fired", fingers: gesture.fingers)
            case let .tap(count):
                self.init(at: at.value, gesture: "fired", fingers: gesture.fingers, taps: count)
            case let .swipe(direction):
                self.init(
                    at: at.value, gesture: "fired", fingers: gesture.fingers,
                    direction: direction.rawValue
                )
            }
        case let .began(gesture, _, _, at):
            self.init(at: at.value, gesture: "began", fingers: gesture.fingers)
        case .moved, .clicked:
            return nil
        case let .ended(gesture, _, at):
            self.init(at: at.value, gesture: "ended", fingers: gesture.fingers)
        }
    }
}
