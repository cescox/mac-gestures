import Clocks
import Foundation
import Observation

/// Keeps the sensor running while the app is on: starts the tap, retries a failed start, replaces
/// it on an Input Monitoring grant, stands it down when switched off. A tap keeps the permission it
/// was created under, so a grant means a new tap.
@MainActor
@Observable
final class Listening {
    /// Whether the app is meant to be listening. Distinct from `isListening`: a tap that cannot
    /// start yet is retried, one switched off is not.
    var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            if isOn { attempt() } else { standDown() }
        }
    }

    private(set) var isListening = false

    /// A backstop only: a missing permission does not make a start fail.
    private static let retriesEvery: TimeInterval = 1

    private let start: @MainActor () -> Bool
    private let stop: @MainActor () -> Void
    private let clock: Scheduling

    /// Takes the retry rather than owning a timer. Builds and starts nothing: `attempt` is the
    /// caller's to make once the graph exists. `isOn` starts wherever the caller says, so a
    /// relaunch with the switch off does not attempt the tap.
    init(
        start: @escaping @MainActor () -> Bool,
        stop: @escaping @MainActor () -> Void,
        clock: Scheduling,
        isOn: Bool = true
    ) {
        self.start = start
        self.stop = stop
        self.clock = clock
        self.isOn = isOn
    }

    func attempt() {
        guard isOn, !isListening else { return }
        isListening = start()

        if isListening {
            clock.cancel()
        } else {
            clock.schedule(in: Self.retriesEvery, repeats: true) { [weak self] in self?.attempt() }
        }
    }

    /// Replaces the tap so it carries the grant, or builds the first one. Nothing while switched
    /// off.
    func permissionGranted() {
        guard isOn else { return }
        if isListening {
            stop()
            isListening = false
        }
        attempt()
    }

    /// Off has to mean off: a retry left running would restart the sensor.
    private func standDown() {
        clock.cancel()
        stop()
        isListening = false
    }
}
