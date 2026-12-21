import Foundation
import OSLog
import Recognition
import Trackpads

/// General's *Debug Logging*: what the app sees and decides, written to the system log. Debug
/// builds only. Lines leave through a closure so a test can check them.
@MainActor
final class DebugLog {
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

    /// The subsystem every line is written under.
    static let subsystem = Bundle.main.bundleIdentifier ?? "unbundled"

    /// Every line is `.public`: a redacted contact would say nothing.
    convenience init() {
        let logger = Logger(subsystem: Self.subsystem, category: "debug")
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
                trackpad.productName ?? "(no product name)",
                trackpad.transport ?? "(no transport)",
                trackpad.serialNumber.map { "serial \($0)" } ?? "(no serial)",
                "surface \(Self.number(trackpad.surfaceWidth))×\(Self.number(trackpad.surfaceHeight))",
                "vendor \(Self.number(trackpad.vendorID)) product \(Self.number(trackpad.productID))",
            ].joined(separator: "  "))
        }
    }

    /// Logged when what is on a trackpad changes, including a trackpad left with none, since a tap
    /// lifted whole is never seen lifted.
    func report(_ contacts: [Contact], at time: Instant) {
        guard isOn else { return }
        let byTrackpad = Dictionary(grouping: contacts, by: \.trackpad)
        let trackpads = Set(byTrackpad.keys).union(lastLogged.keys)

        for trackpad in trackpads.sorted(by: { $0.value < $1.value }) {
            let onIt = (byTrackpad[trackpad] ?? []).sorted { $0.id < $1.id }
            let shape = onIt
                .map { "\($0.id)\($0.lifted == nil ? "d" : "l")" }
                .joined(separator: ",")
            let previous = lastLogged.updateValue(shape, forKey: trackpad)
            guard previous != shape else { continue }

            if previous == nil { write("trackpad \(trackpad.value) first seen") }
            let touching = onIt.isEmpty
                ? "nothing on it" : onIt.map(Self.describe).joined(separator: "  ")
            write(String(format: "trackpad %ld  t=%.3f  %@", trackpad.value, time.value, touching))
        }
    }

    func report(_ event: GestureEvent) {
        guard isOn else { return }
        let what: String
        switch event {
        case let .tapped(tap, at):
            what = String(
                format: "tap  %ldF  %.0f ms  travel %.1f mm",
                tap.fingers, (at - tap.landed) * 1000, tap.travel.value
            )
        case let .strayed(stroke, _):
            what = String(format: "strayed %.1f mm", stroke.travel.value)
        case let .clicked(fingers, _):
            what = String(format: "button up  %ld held", fingers.count)
        case let .fired(gesture, _):
            what = "gesture \(gesture)"
        case let .began(gesture, _, _, _):
            what = "began \(gesture)"
        case let .ended(gesture, _, _):
            what = "ended \(gesture)"
        case .moved:
            return
        }
        write(String(format: "t=%.3f  %@", event.at.value, what))
    }

    /// Stamped at the instant the gesture settled, to match the gesture line.
    func report(withheld gesture: Gesture, by owner: BoundActions.Owner, at time: Instant) {
        guard isOn else { return }
        let name = switch owner {
        case let .macOS(option): option.name
        case .middleDrag: Gesture.middleDrag
        }
        write(String(format: "t=%.3f  withheld %@ — %@ has it", time.value, "\(gesture)", name))
    }

    /// Unstamped: the failure arrives at no instant the engine knows.
    func report(failed launch: Action.Launch, because reason: String) {
        guard isOn else { return }
        let what = switch launch {
        case let .app(url): "app \(url.path)"
        case let .webAddress(url): "web address \(url.absoluteString)"
        case let .shortcut(name): "Shortcut \(name)"
        }
        write("could not launch \(what) — \(reason)")
    }

    /// What is on the glass comes through `report(_:at:)`.
    func report(_ event: TrackpadEvent, at time: Instant) {
        guard isOn else { return }
        switch event {
        case .touches, .pressed, .released:
            break
        case .disconnected:
            write("a trackpad was disconnected — what it held goes once the others have reported")
        case .gap:
            write("the system switched the tap off — switched back on, and every touch forgotten")
        case .stopped:
            lastLogged.removeAll()
            write("listening stopped — everything on the glass dropped")
        }
    }

    func reportDeparturesUnwatched() {
        guard isOn else { return }
        write("could not watch for departures — fingers on a trackpad that leaves stay until listening stops")
    }

    private static func number(_ value: Int?) -> String {
        value.map(String.init) ?? "?"
    }

    private static func describe(_ contact: Contact) -> String {
        String(
            format: "@%ld %@ %.1f,%.1f mm",
            contact.id,
            contact.lifted == nil ? "down" : "lifted",
            contact.position.x,
            contact.position.y
        )
    }
}
