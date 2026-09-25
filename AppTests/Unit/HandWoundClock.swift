import Clocks
import Foundation

/// The clock wound by hand: it never comes round on its own, so a test says when.
@MainActor
final class HandWoundClock: Scheduling {
    private(set) var seconds: TimeInterval?
    private var pending: (@MainActor () -> Void)?

    func schedule(
        in seconds: TimeInterval, repeats: Bool, _ fire: @escaping @MainActor () -> Void
    ) {
        self.seconds = seconds
        pending = fire
    }

    func cancel() {
        seconds = nil
        pending = nil
    }

    /// Fires as the run loop would, then lets whatever the work started run. A repeating retry
    /// stays scheduled afterwards, which is what makes "off cancels it" a claim worth testing.
    func fire() async {
        pending?()
        await Task.yield()
    }
}
