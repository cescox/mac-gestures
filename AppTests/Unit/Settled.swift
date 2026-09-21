import Recognition

/// One settled stroke written as a literal: fingers landed together, clear of the edges, lifted
/// inside the tap window, so a suite asserts on readings and never on the engine's judging.
enum Settled {
    static func tap(fingers: Int, on trackpad: Int = 1) -> Stroke {
        Stroke(
            contacts: (1 ... fingers).map { contact($0, on: trackpad, slid: 0) },
            tapWindowCloses: landed + Thresholds().tapWindow
        )
    }

    /// Three fingers that strayed, so the hand went nowhere together and nothing reads as a swipe.
    static func refusal(travelling distance: Double) -> Stroke {
        Stroke(
            contacts: zip(1 ... 3, [distance, -distance, 0]).map { contact($0, on: 1, slid: $1) },
            tapWindowCloses: landed + Thresholds().tapWindow
        )
    }

    private static let landed: Instant = 0
    private static let lifted: Instant = 0.070
    private static let size = Size(millimetresWide: 156, high: 110)

    private static func contact(_ finger: Int, on trackpad: Int, slid distance: Double) -> Contact {
        let origin = Position(x: Double(finger) * 20, y: 20)
        return Contact(
            touch: Touch(value: finger), trackpad: TrackpadNumber(value: trackpad), size: size,
            origin: origin, position: Position(x: origin.x + distance, y: origin.y),
            landed: landed, lifted: lifted, travel: Millimetres(abs(distance))
        )
    }
}
