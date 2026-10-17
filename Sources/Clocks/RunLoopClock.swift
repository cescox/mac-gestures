import Foundation

/// One `Timer` on the main run loop, in common modes like the event tap's source: in the default
/// mode alone it would not fire while a menu is open, though touches keep arriving.
///
/// A replaced timer must be invalidated or it fires twice. Each caller holds its own clock.
@MainActor
public final class RunLoopClock: Scheduling {
    private var timer: Timer?
    /// Held here, not captured by the timer's `@Sendable` block, so it stays on this actor.
    private var fire: (() -> Void)?

    public init() {}

    /// The run loop keeps the timer alive until it is invalidated.
    isolated deinit {
        timer?.invalidate()
    }

    /// Runs `fire` inside the timer's callback, never a later turn: a tap is published at one of
    /// these deadlines, and a turn's delay shows on the pad.
    public func schedule(
        in seconds: TimeInterval, repeats: Bool, _ fire: @escaping @MainActor () -> Void
    ) {
        cancel()
        self.fire = fire

        let timer = Timer(timeInterval: seconds, repeats: repeats) { [weak self] _ in
            // Added to the main run loop below, so this block is already on the main thread.
            MainActor.assumeIsolated { self?.fire?() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func cancel() {
        timer?.invalidate()
        timer = nil
        fire = nil
    }
}
