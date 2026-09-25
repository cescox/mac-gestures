import Foundation
import OSLog
import Recognition
import Trackpads

/// Where the app's output goes until a readout exists. Lines leave through a closure so the drop
/// and forget rules can be tested; `os_log` rather than stdout, so a terminal's grant is not
/// inherited.
@MainActor
final class TrackpadLog {
    /// Whether anything is written. Switching off forgets which trackpads have been seen, so a log
    /// turned on mid-session does not start on a trackpad it never introduced.
    var isOn = true {
        didSet {
            if oldValue, !isOn { lastLogged.removeAll() }
        }
    }

    private let write: (String) -> Void
    /// The last shape logged for each trackpad; its absence marks a first mention.
    private var lastLogged: [TrackpadNumber: String] = [:]

    /// Writes through `os_log` under the app's own identifier. Every line is `.public`: a redacted
    /// line would say nothing.
    convenience init() {
        let logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "unbundled",
            category: "contacts"
        )
        self.init { logger.notice("\($0, privacy: .public)") }
    }

    init(write: @escaping (String) -> Void) {
        self.write = write
    }

    /// Logged once at launch. An empty registry is said: with a trackpad attached it means the
    /// sandbox hides it.
    func report(_ trackpads: [Trackpad]) {
        guard isOn else { return }
        guard !trackpads.isEmpty else {
            write("no trackpads in the IORegistry — none attached, or the sandbox hides them")
            return
        }
        for trackpad in trackpads {
            write([
                "trackpad \(trackpad.id)",
                trackpad.name ?? "(no product name)",
                trackpad.transport ?? "(no transport)",
                trackpad.serialNumber.map { "serial \($0)" } ?? "(no serial)",
                "surface \(Self.number(trackpad.surfaceWidth))×\(Self.number(trackpad.surfaceHeight))",
                "vendor \(Self.number(trackpad.vendorID)) product \(Self.number(trackpad.productID))",
            ].joined(separator: "  "))
        }
    }

    /// Logged when what is on a trackpad changes, never on every event: this runs inside the event
    /// tap's callback, and macOS disables a tap whose callback is slow, which reads as silence.
    func report(_ samples: [Sample], at time: Instant) {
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
    func report(_ outcome: Outcome) {
        guard isOn else { return }
        let what = switch outcome {
        case let .accepted(tap, at):
            String(
                format: "tap  %ldF  %.0f ms  travel %.1f mm",
                tap.fingers, (at - tap.landed) * 1000, tap.travel.value
            )
        case let .refused(stroke, _):
            String(format: "travelled %.1f mm", stroke.travel.value)
        case let .fired(gesture, _):
            "gesture \(gesture)"
        }
        write(String(format: "t=%.3f  %@", outcome.at.value, what))
    }

    /// Logged when a bound gesture is left to macOS, naming the option that has it, stamped like
    /// the gesture line. The name arrives already worded.
    func report(withheld gesture: Gesture, by option: String, at time: Instant) {
        guard isOn else { return }
        write(String(format: "t=%.3f  withheld %@ — %@ has it", time.value, "\(gesture)", option))
    }

    /// Words a condition the sensor can only state.
    func report(_ notice: Notice) {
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
            "could not watch for departures — fingers on a trackpad that leaves stay until listening stops"
        }
        write(line)
    }

    private static func number(_ value: Int?) -> String {
        value.map(String.init) ?? "?"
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
