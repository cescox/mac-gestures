import Foundation
import TrackpadMonitor
import TrackpadSensor

// The live clocks the engine takes: an alarm that goes off once, and a retry that keeps asking.
// Two types, not one: one object at both seams would let a cancel on either stop the other's.

/// The live alarm: goes off once, replaced whenever the deadline moves.
@MainActor
public final class TimerAlarm: Alarm {
    private let timer = RunLoopTimer()

    public init() {}

    public func ring(in delay: TimeInterval, _ fire: @escaping () -> Void) {
        timer.once(after: delay, fire)
    }

    public func cancel() {
        timer.cancel()
    }
}

/// The live retry: keeps asking until it is cancelled.
///
/// A clock rather than an edge: `tccd`'s permission notification is undocumented, and the app
/// touches only what is sanctioned.
@MainActor
public final class TimerRetry: Retry {
    private let timer = RunLoopTimer()

    public init() {}

    public func every(_ interval: TimeInterval, _ attempt: @escaping () -> Void) {
        timer.every(interval, attempt)
    }

    public func cancel() {
        timer.cancel()
    }
}

/// One `Timer` on the main run loop, and the care it takes to put one there and take it off.
@MainActor
private final class RunLoopTimer {
    // `nonisolated(unsafe)` because `deinit` is not isolated and must invalidate it.
    private nonisolated(unsafe) var timer: Timer?
    /// Held here, not captured by the timer's `@Sendable` block, so it stays on this actor.
    private var fire: (() -> Void)?

    /// The run loop holds the timer whether or not anything holds this; invalidating takes it off.
    deinit {
        timer?.invalidate()
    }

    func once(after delay: TimeInterval, _ fire: @escaping () -> Void) {
        schedule(delay, repeats: false, fire)
    }

    func every(_ interval: TimeInterval, _ fire: @escaping () -> Void) {
        schedule(interval, repeats: true, fire)
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
        fire = nil
    }

    private func schedule(_ interval: TimeInterval, repeats: Bool, _ fire: @escaping () -> Void) {
        cancel()
        self.fire = fire

        let timer = Timer(timeInterval: interval, repeats: repeats) { [weak self] _ in
            // Added to the main run loop below, so this block is already on the main thread.
            MainActor.assumeIsolated { self?.fire?() }
        }
        // Common modes, matching the event tap's run loop source: frames keep arriving while a menu
        // is open, and a timer in the default mode alone would not fire until it closed.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
