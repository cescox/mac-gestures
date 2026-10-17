import Recognition

/// Whole taps, one line each. Hands out a fresh touch number per finger, as the stream does: a
/// reused number would put the dropout interval in the way of tests not about it.
struct Tapping {
    private var last = 0

    /// Nothing is discardable: a clear trackpad settles its tap in the very read that lifts it.
    mutating func tap(
        _ fingers: Int, landing: Instant, lifting: Instant, on trackpad: Int = 1,
        through recogniser: inout Recogniser
    ) -> [GestureEvent] {
        let touches = (0 ..< fingers).map { _ -> Int in
            last += 1
            return last
        }
        return recogniser.read(touches.map { down($0, on: trackpad) }, at: landing)
            + recogniser.read(touches.map { up($0, on: trackpad) }, at: lifting)
    }
}
