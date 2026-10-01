import Foundation
import Recognition

public extension Recording {
    /// A recording file read back as the stream reported it, the form the engine is scored from. A
    /// mark is what the engine concluded when the file was made, so it is never read: replaying it
    /// would hand the engine its own answers.
    enum Reader {
        public enum Event {
            case report([Reading], at: Instant)
            case press(Press)
        }

        /// What a file can hold that cannot be replayed. Skipping any would be a silent miscount,
        /// so each stops the run.
        public enum Unreadable: Error {
            /// A line that is none of the four shapes. Skipping it would replay what is left as if
            /// nothing had been lost, and a silence scores as a pass.
            case line(Int)
            case unstatedTrackpad(Int)
            case unknownPhase(String)
            case positionNotNormalised(x: Double, y: Double)
        }

        public static func events(of file: URL) throws -> [Event] {
            let text = try String(contentsOf: file, encoding: .utf8)
            var sizes: [Int: Size] = [:]
            var events: [Event] = []

            for (number, text) in text.split(separator: "\n", omittingEmptySubsequences: false)
                .enumerated() {
                if text.isEmpty { continue }
                guard let line = try? Line.from(Data(text.utf8)) else {
                    throw Unreadable.line(number + 1)
                }
                switch line {
                case let .trackpad(trackpad):
                    sizes[trackpad.trackpad] = Size(
                        millimetresWide: trackpad.width, high: trackpad.height
                    )
                case let .report(report):
                    guard let size = sizes[report.trackpad] else {
                        throw Unreadable.unstatedTrackpad(report.trackpad)
                    }
                    events.append(.report(
                        try report.touches.map { try reading($0, on: report.trackpad, size) },
                        at: Instant(report.at)
                    ))
                case let .press(press):
                    events.append(.press(Press(
                        at: Instant(press.at), button: press.button, clicks: press.clicks,
                        flags: press.flags
                    )))
                case .mark:
                    break
                }
            }
            return events
        }

        private static func reading(
            _ touch: Line.Report.Touch, on trackpad: Int, _ size: Size
        ) throws -> Reading {
            guard let phase = Line.phase(from: touch.phase) else {
                throw Unreadable.unknownPhase(touch.phase)
            }
            // Checked, not assumed: a file in millimetres, or points, or from the top left keeps
            // its keys but puts every finger somewhere it never was, and the corpus quietly scores
            // something else.
            guard (0 ... 1).contains(touch.x), (0 ... 1).contains(touch.y) else {
                throw Unreadable.positionNotNormalised(x: touch.x, y: touch.y)
            }
            return Reading(
                identity: touch.identity, trackpad: trackpad,
                position: Point(x: touch.x, y: touch.y), phase: phase, size: size
            )
        }
    }
}
