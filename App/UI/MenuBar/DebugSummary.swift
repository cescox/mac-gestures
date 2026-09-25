import Recognition
import Trackpads

/// What the app is making of the glass, readable from the status menu: contacts counted, the last
/// gesture, the trackpads attached.

/// Debug scaffolding that goes as one piece, so nothing here is localised. It counts what arrives
/// rather than asking the log, which is an output.
@MainActor
final class DebugSummary {
    /// Counted for the life of the process and never reset: a launch-to-date total, not a current
    /// one.
    private var samples = 0
    private var trackpads: Set<TrackpadNumber> = []
    /// The last gesture recognised.
    private var lastGesture: Gesture?
    init() {}

    func record(_ samples: [Sample]) {
        self.samples += samples.count
        for sample in samples { trackpads.insert(sample.trackpad) }
    }

    /// Only a gesture shows: a tap and a refusal are steps towards one, and this surface says what
    /// the app decided.
    func record(_ outcome: Outcome) {
        if case let .fired(gesture, _) = outcome { lastGesture = gesture }
    }

    func record(_ notice: Notice) {
        // The sensor has dropped these numbers and never reissues one.
        if case .trackpadsForgotten = notice { trackpads.removeAll() }
    }

    /// What the summary has to say, as values so it can be checked without drawing anything.
    /// `state` is `Listening`'s as the menu opened, `attached` the registry as read then.
    struct Lines {
        let state: String
        let lastGesture: String?
        let trackpads: [String]
    }

    func lines(state: Listening.State, attached: [Trackpad]) -> Lines {
        Lines(
            state: line(for: state, outOf: attached.count),
            lastGesture: lastGesture.map { "Last gesture: \($0)" },
            trackpads: attached.map { trackpad in
                let transport = trackpad.transport.map { " — \($0)" } ?? ""
                return "\(trackpad.productName ?? "Trackpad")\(transport)"
            }
        )
    }

    /// The top line: what is arriving, or why nothing is. Worded from `Listening.state`, so it
    /// cannot tell a different story from the row above it. Two counts, because either alone
    /// misleads.
    private func line(for state: Listening.State, outOf attached: Int) -> String {
        // Literals, not the string catalog: scaffolding that goes as one piece, never translated.
        switch state {
        case .permissionMissing: return "No tap without the permission"
        case .switchedOff: return "Off"
        case .notStarted: return "The tap would not start"
        case .watching: break
        }
        guard samples > 0 else { return "No contacts yet" }
        return "\(samples) samples from \(trackpads.count) of \(attached) trackpad\(attached == 1 ? "" : "s")"
    }
}
