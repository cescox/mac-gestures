import Foundation

/// Asks again, on a clock of its own, until told to stop. A test winds it itself, so that off
/// stopping the asking as well as the tap is asserted rather than waited for.
@MainActor
public protocol Retry {
    func every(_ interval: TimeInterval, _ attempt: @escaping () -> Void)
    func cancel()
}

/// Keeps the contact source running while the app is on: starts it, retries until it starts,
/// and stands it down when the app is switched off.
/// Retries on a clock of its own, because whoever granted the permission has gone back to their
/// trackpad. It asks by creating the tap, which stays honest after launch and raises no prompt.
@MainActor
public final class Listening {
    /// Whether the app is meant to be listening. Distinct from `isListening`: a tap that cannot
    /// start yet is retried, one switched off is not.
    public var isOn = true {
        didSet {
            guard isOn != oldValue else { return }
            if isOn { attempt() } else { standDown() }
        }
    }

    public private(set) var isListening = false

    /// How often a refused start is asked again: short enough that a grant takes effect while the
    /// person is still looking at the pane they granted it in.
    private static let interval: TimeInterval = 1

    private let start: @MainActor () -> Bool
    private let stop: @MainActor () -> Void
    private let retry: Retry
    /// Whether a retry is running, which only this object can know: `Retry` is told, never asked.
    private var retrying = false

    /// Takes the retry rather than owning a timer. Builds and starts nothing: starting here would
    /// put the tap in the run loop while the graph around it is half-built.
    public init(
        start: @escaping @MainActor () -> Bool,
        stop: @escaping @MainActor () -> Void,
        retry: Retry
    ) {
        self.start = start
        self.stop = stop
        self.retry = retry
    }

    public func attempt() {
        guard isOn, !isListening else { return }
        isListening = start()

        if isListening {
            retry.cancel()
            retrying = false
        } else if !retrying {
            retrying = true
            retry.every(Self.interval) { [weak self] in self?.attempt() }
        }
    }

    /// Off has to mean off: a retry left running would restart the source.
    private func standDown() {
        retry.cancel()
        retrying = false
        stop()
        isListening = false
    }
}
