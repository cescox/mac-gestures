import Recognition
import Trackpads

/// What the app is making of the glass, readable from the status menu: contacts counted, the last
/// gesture, the trackpads attached.
/// Scaffolding, debug builds only, so nothing here is localised. It counts what arrives rather than
/// asking the log.
@MainActor
final class StatusMenuDebug {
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
    /// `attached` is the registry as read when the menu opened.
    struct Lines {
        let state: String
        let lastGesture: String?
        let trackpads: [String]
    }

    func lines(listening: Listening, attached: [Trackpad]) -> Lines {
        Lines(
            state: state(listening: listening, outOf: attached.count),
            lastGesture: lastGesture.map { "Last gesture: \($0)" },
            trackpads: attached.map { trackpad in
                let transport = trackpad.transport.map { " — \($0)" } ?? ""
                return "\(trackpad.name ?? "Trackpad")\(transport)"
            }
        )
    }

    /// The top line: what is arriving, or that nothing is. Says nothing about the permission; the
    /// status item tells that. Two counts, because either alone misleads.
    private func state(listening: Listening, outOf attached: Int) -> String {
        // Off ahead of everything else: switched off, the app is not listening on purpose, and
        // reporting that as a denial would send someone looking for one.
        guard listening.isOn else { return "Off" }
        guard listening.isListening else { return "The tap would not start" }
        guard samples > 0 else { return "No contacts yet" }
        return "\(samples) samples from \(trackpads.count) of \(attached) trackpad\(attached == 1 ? "" : "s")"
    }
}
