import Foundation
import OSLog
import Recognition
import Trackpads

/// Where the app's output goes until a readout exists. Lines leave through a closure so the drop
/// and forget rules can be tested; `os_log` rather than stdout, so a terminal's grant is not
/// inherited.
@MainActor
public final class TrackpadLog {
    /// Whether anything is written. Switching off forgets which trackpads have been seen, so a log
    /// turned on mid-session does not start on a trackpad it never introduced.
    public var isOn = true {
        didSet {
            if oldValue, !isOn { lastLogged.removeAll() }
        }
    }

    private let write: (String) -> Void
    /// The last shape logged for each trackpad; its absence marks a first mention.
    private var lastLogged: [TrackpadNumber: String] = [:]

    /// Writes through `os_log` under the app's own identifier. Every line is `.public`: a redacted
    /// line would say nothing.
    public convenience init() {
        let logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "unbundled",
            category: "contacts"
        )
        self.init { logger.notice("\($0, privacy: .public)") }
    }

    public init(write: @escaping (String) -> Void) {
        self.write = write
    }

    /// What the IORegistry says is attached, logged once at launch, already worded by the caller.
    /// An empty registry with a trackpad attached would mean the sandbox hides it.
    public func report(registry lines: [String]) {
        guard isOn else { return }
        for line in lines { write(line) }
    }

    /// Logged when what is on a trackpad changes, never on every event: this runs inside the event
    /// tap's callback, and macOS disables a tap whose callback is slow, which reads as silence.
    public func report(_ samples: [Sample], at time: Instant) {
        guard isOn else { return }
        let byTrackpad = Dictionary(grouping: samples, by: \.trackpad)

        for trackpad in byTrackpad.keys.sorted(by: { $0.value < $1.value }) {
            // In touch order: the stream lists the same touches in varying order, which is not a
            // change.
            let onIt = (byTrackpad[trackpad] ?? []).sorted { $0.touch.value < $1.touch.value }
            let shape = onIt
                .map { "\($0.touch.value)\($0.phase == .down ? "d" : "l")" }
                .joined(separator: ",")
            let previous = lastLogged.updateValue(shape, forKey: trackpad)
            guard previous != shape else { continue }

            if previous == nil { write("trackpad \(trackpad.value) first seen") }
            let touching = onIt.map(Self.describe).joined(separator: "  ")
            let line = String(format: "trackpad %ld  t=%.3f  %@", trackpad.value, time.value, touching)
            write(line)
        }
    }

    /// Logged for every outcome, at the instant it settled.
    public func report(_ outcome: Outcome) {
        guard isOn else { return }
        let what: String
        let time: Instant
        switch outcome {
        case let .accepted(tap, at):
            what = String(
                format: "tap  %ldF  %.0f ms  travel %.1f mm",
                tap.fingers, (at - tap.landed) * 1000, tap.travel.value
            )
            time = at
        case let .refused(stroke, at):
            what = String(format: "travelled %.1f mm", stroke.travel.value)
            time = at
        case let .fired(gesture, at):
            what = "gesture \(gesture)"
            time = at
        }
        write(String(format: "t=%.3f  %@", time.value, what))
    }

    /// Logged when a bound gesture is left to macOS, naming the option that has it, stamped like
    /// the gesture line. The name arrives already worded.
    public func report(withheld gesture: Gesture, by option: String, at time: Instant) {
        guard isOn else { return }
        write(String(format: "t=%.3f  withheld %@ — %@ has it", time.value, "\(gesture)", option))
    }

    /// Words a condition the sensor can only state.
    public func report(_ notice: Notice) {
        guard isOn else { return }
        // Acted on, not only worded: this is keyed on numbers the sensor has just dropped.
        if case .trackpadsForgotten = notice { lastLogged.removeAll() }

        let line = switch notice {
        case .tapReenabled:
            "the system switched the tap off — switched back on, and every touch forgotten"
        case .trackpadLeft:
            "a trackpad left the registry — what it held goes once the others have reported"
        case .trackpadsForgotten:
            "listening stopped — trackpad and touch numbers dropped"
        case .departuresUnwatched:
            "could not watch for departures — trackpads will never be forgotten"
        }
        write(line)
    }

    private static func describe(_ sample: Sample) -> String {
        String(
            format: "@%ld %@ %.1f,%.1f mm",
            sample.touch.value,
            sample.phase == .down ? "down" : "lifted",
            sample.position.x,
            sample.position.y
        )
    }
}
