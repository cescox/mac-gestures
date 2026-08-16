import ContactSource
import Foundation
import OSLog
import Frames
import Recogniser

/// Where the app's whole output goes until a readout exists. `os_log` rather than stdout: a binary
/// started from a terminal would inherit that terminal's Input Monitoring grant.
@MainActor
final class ContactLog {
    /// The fallback is unreachable, and named so that if that stops being true the log says so.
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "unbundled",
        category: "contacts"
    )
    /// The last shape logged for each trackpad; its absence marks a trackpad's first frame.
    private var lastLogged: [TrackpadNumber: String] = [:]

    /// What the IORegistry says is attached, logged once at launch.
    func report(_ trackpads: [Trackpad]) {
        guard !trackpads.isEmpty else {
            logger.notice("no trackpads in the IORegistry — none attached, or the sandbox hides them")
            return
        }
        for trackpad in trackpads {
            let line = [
                "trackpad \(trackpad.id)",
                trackpad.name ?? "(no product name)",
                trackpad.transport ?? "(no transport)",
                trackpad.serialNumber.map { "serial \($0)" } ?? "(no serial)",
                "surface \(trackpad.surfaceWidth.map(String.init) ?? "?")×\(trackpad.surfaceHeight.map(String.init) ?? "?")",
                "vendor \(trackpad.vendorID.map(String.init) ?? "?") product \(trackpad.productID.map(String.init) ?? "?")",
            ].joined(separator: "  ")
            logger.notice("\(line, privacy: .public)")
        }
    }

    /// Logged when the contacts change, never per frame: this runs inside the event tap's callback,
    /// and macOS disables a tap whose callback is slow.
    func report(_ frame: Frame) {
        let shape = frame.contacts.map { "\($0.number.value)\($0.phase == .down ? "d" : "l")" }.joined(separator: ",")
        let previous = lastLogged.updateValue(shape, forKey: frame.trackpad)
        guard previous != shape else { return }

        if previous == nil {
            let size = String(format: "%.0f×%.0f mm", frame.size.width, frame.size.height)
            logger.notice("trackpad \(frame.trackpad.description, privacy: .public) first seen — \(size, privacy: .public)")
        }

        let contacts = frame.contacts.map(Self.describe).joined(separator: "  ")
        let line = String(format: "trackpad %@  t=%.3f  %@", frame.trackpad.description, frame.time, contacts)
        logger.notice("\(line, privacy: .public)")
    }

    /// Logged for every recognition, with the instant the recogniser gave for it: a recognition
    /// carries no time of its own, so a wait can only be read off two lines that each carry one.
    func report(_ recognition: Recognition, at time: TimeInterval) {
        // The reason is the engine's own word: a reworded log could not be read against its
        // tallies.
        let what = switch recognition {
        case let .tapAccepted(metrics): "tap  \(Self.describe(metrics))"
        case let .tapRefused(metrics, reason): "refused \(reason)  \(Self.describe(metrics))"
        case let .gesture(gesture): "gesture \(gesture)"
        }
        let line = String(format: "t=%.3f  %@", time, what)
        logger.notice("\(line, privacy: .public)")
    }

    /// Words a notice for the log: how facts read is the app's business, not the engine's.
    func report(_ notice: Notice) {
        // Acted on, not only worded: keyed on numbers the source has just dropped.
        if case .trackpadsForgotten = notice { lastLogged.removeAll() }

        let line = switch notice {
        case .tapReenabled:
            "the system switched the tap off — switched back on, and every contact forgotten"
        case .trackpadsForgotten:
            "a trackpad left the registry — trackpad and contact numbers dropped"
        case .departuresUnwatched:
            "could not watch for departures — trackpads will never be forgotten"
        }
        logger.notice("\(line, privacy: .public)")
    }

    /// A cohort's whole life in one clause, in the units a threshold is written in.
    private static func describe(_ metrics: CohortMetrics) -> String {
        String(
            format: "%ldF  %.0f ms  lift %.0f ms  travel %.1f mm  span %.0f mm",
            metrics.fingers,
            metrics.duration * 1000,
            metrics.liftSpread * 1000,
            metrics.maxTravel.value,
            metrics.span.value
        )
    }

    private static func describe(_ contact: Contact) -> String {
        String(
            format: "%@ %@ %.3f,%.3f",
            contact.number.description,
            contact.phase == .down ? "down" : "lifted",
            contact.position.x,
            contact.position.y
        )
    }
}
