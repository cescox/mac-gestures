import ContactSource
import Foundation

/// Keeps the contact source running: starts it, and keeps trying until it starts.
///
/// Nothing announces an Input Monitoring grant, so it retries on its own clock until a start works.
/// A refused tap raises no prompt, so retrying costs nothing.
@MainActor
final class Listening {
    private(set) var isListening = false
    private let start: @MainActor () -> Bool
    // `nonisolated(unsafe)` because `deinit` is not isolated; touched only in `attempt` and
    // `deinit`.
    private nonisolated(unsafe) var retry: Timer?

    init(start: @escaping @MainActor () -> Bool) {
        self.start = start

        // Request up front rather than waiting for the failing tap to raise the alert; launch is
        // the one moment preflight can be trusted.
        if !InputMonitoring.isGranted { InputMonitoring.request() }
        attempt()
    }

    /// The run loop holds the timer and the timer holds this object: without this, a dropped
    /// `Listening` keeps firing for the life of the process.
    deinit {
        retry?.invalidate()
    }

    func attempt() {
        guard !isListening else { return }
        isListening = start()

        if isListening {
            retry?.invalidate()
            retry = nil
        } else if retry == nil {
            retry = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.attempt() }
            }
        }
    }
}
