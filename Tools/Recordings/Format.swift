import Foundation
import Frames

/// The shape a recording has on disk, in the one place that both writes it and reads it.
///
/// Deliberately not `Frame`'s `Codable`: a recording written today must still decode when `Frame`
/// changes. One JSON object per line, keys sorted, so a re-encode is byte-stable.
enum Format {
    enum Line {
        case frame(Written)
        case declaration(Declared)
    }

    /// Reads a line, whichever of the two it is: told apart by a key each shape has and the other
    /// lacks.
    static func line(from data: Data) throws -> Line {
        if let declared = try? decoder.decode(Declared.self, from: data) { return .declaration(declared) }
        return .frame(try decoder.decode(Written.self, from: data))
    }

    static func data(of frame: Written) throws -> Data { try encoder.encode(frame) }
    static func data(of declaration: Declared) throws -> Data { try encoder.encode(declaration) }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    // MARK: - The shapes

    /// No size: the trackpad's dimensions are stated once in the declaration.
    struct Written: Codable {
        struct Contact: Codable {
            let number: Int
            let phase: Phase
            let x: Double
            let y: Double
            /// `NSTouch.isResting`, present only in older recordings: the product does not read it.
            let systemResting: Bool?
        }

        let contacts: [Contact]
        let time: TimeInterval
        let trackpad: Int
    }

    enum Phase: String, Codable {
        case down
        case lifted
    }

    struct Declared: Codable {
        struct Trackpad: Codable {
            let height: Double
            let number: Int
            let width: Double
        }

        struct Cut: Codable {
            let derived: String
            let first: Int
            let last: Int
            let parent: String
            let sha256: String
        }

        /// One claim, in whichever of its two shapes, told apart by a key one has and the other
        /// lacks.
        ///
        /// `botched` is written only when true, so a re-encode is byte-stable.
        enum Claim: Codable {
            case counted(established: Established, fingers: Int, taps: Int, times: Int, botched: Bool)
            case uncounted(Uncounted)

            enum Established: String, Codable {
                case stated
                case readBack = "read-back"
                case recalled
            }

            enum Uncounted: String, Codable {
                case provocation
                case stagedNormality = "staged-normality"
                case incidental
            }

            private enum CodingKeys: String, CodingKey {
                case botched, established, fingers, taps, times
                case uncounted = "protocol"
            }

            init(from decoder: any Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                if let uncounted = try container.decodeIfPresent(Uncounted.self, forKey: .uncounted) {
                    self = .uncounted(uncounted)
                    return
                }
                self = .counted(
                    established: try container.decode(Established.self, forKey: .established),
                    fingers: try container.decode(Int.self, forKey: .fingers),
                    taps: try container.decode(Int.self, forKey: .taps),
                    times: try container.decode(Int.self, forKey: .times),
                    botched: try container.decodeIfPresent(Bool.self, forKey: .botched) ?? false
                )
            }

            func encode(to encoder: any Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                switch self {
                case let .counted(established, fingers, taps, times, botched):
                    if botched { try container.encode(true, forKey: .botched) }
                    try container.encode(established, forKey: .established)
                    try container.encode(fingers, forKey: .fingers)
                    try container.encode(taps, forKey: .taps)
                    try container.encode(times, forKey: .times)
                case let .uncounted(uncounted):
                    try container.encode(uncounted, forKey: .uncounted)
                }
            }
        }

        /// Absent from declarations written before claims existed, which must keep decoding.
        let claims: [Claim]?
        let cut: Cut?
        let machine: String
        let note: String
        let recorded: Date
        let seconds: TimeInterval
        let trackpads: [Trackpad]
    }

}

// MARK: - Between the wire and a frame

extension Format.Written {
    init(_ frame: Frame) {
        contacts = frame.contacts.map {
            Contact(
                number: $0.number.value,
                phase: $0.phase == .down ? .down : .lifted,
                x: $0.position.x,
                y: $0.position.y,
                systemResting: nil
            )
        }
        time = frame.time
        trackpad = frame.trackpad.value
    }

    /// The size comes from the declaration, not the line.
    func frame(on size: Frames.Size) -> Frame {
        Frame(
            trackpad: TrackpadNumber(value: trackpad),
            size: size,
            time: time,
            contacts: contacts.map {
                Frames.Contact(
                    number: ContactNumber(value: $0.number),
                    position: Point(x: $0.x, y: $0.y),
                    phase: $0.phase == .down ? .down : .lifted
                )
            }
        )
    }
}

extension Format.Declared {
    init(_ declaration: Declaration) {
        claims = declaration.claims.isEmpty ? nil : declaration.claims.map(Claim.init)
        cut = declaration.cut.map {
            Cut(derived: $0.derived, first: $0.lines.lowerBound, last: $0.lines.upperBound,
                parent: $0.parent, sha256: $0.sha256)
        }
        machine = declaration.machine
        note = declaration.note
        recorded = declaration.recorded
        seconds = declaration.seconds
        trackpads = declaration.trackpads.map {
            Trackpad(height: $0.size.height, number: $0.number.value, width: $0.size.width)
        }
    }

    var declaration: Declaration {
        Declaration(
            recorded: recorded,
            machine: machine,
            trackpads: trackpads.map {
                Declaration.Trackpad(
                    number: TrackpadNumber(value: $0.number),
                    size: Frames.Size(millimetresWide: $0.width, high: $0.height)
                )
            },
            seconds: seconds,
            note: note,
            claims: (claims ?? []).map(\.claim),
            cut: cut.map {
                Declaration.Cut(parent: $0.parent, sha256: $0.sha256,
                                lines: $0.first...$0.last, derived: $0.derived)
            }
        )
    }
}

extension Format.Declared.Claim {
    init(_ claim: Recordings.Claim) {
        switch claim {
        case let .counted(counted):
            self = .counted(
                established: Established(counted.established),
                fingers: counted.fingers, taps: counted.taps, times: counted.times,
                botched: counted.botched
            )
        case let .uncounted(uncounted):
            self = .uncounted(Uncounted(uncounted))
        }
    }

    var claim: Recordings.Claim {
        switch self {
        case let .counted(established, fingers, taps, times, botched):
            .counted(.init(
                fingers: fingers, taps: taps, times: times,
                established: established.established, botched: botched
            ))
        case let .uncounted(uncounted):
            .uncounted(uncounted.uncounted)
        }
    }
}

extension Format.Declared.Claim.Established {
    init(_ established: Recordings.Claim.Established) {
        switch established {
        case .stated: self = .stated
        case .readBack: self = .readBack
        case .recalled: self = .recalled
        }
    }

    var established: Recordings.Claim.Established {
        switch self {
        case .stated: .stated
        case .readBack: .readBack
        case .recalled: .recalled
        }
    }
}

extension Format.Declared.Claim.Uncounted {
    init(_ uncounted: Recordings.Claim.Uncounted) {
        switch uncounted {
        case .provocation: self = .provocation
        case .stagedNormality: self = .stagedNormality
        case .incidental: self = .incidental
        }
    }

    var uncounted: Recordings.Claim.Uncounted {
        switch self {
        case .provocation: .provocation
        case .stagedNormality: .stagedNormality
        case .incidental: .incidental
        }
    }
}
