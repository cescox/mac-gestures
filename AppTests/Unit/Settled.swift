import Recognition

/// One stroke settled through the engine: nothing outside `Recognition` makes a stroke, and one
/// invented by hand could be a shape the engine never produces.
enum Settled {
    static func tap(fingers: Int, on trackpad: Int = 1) -> Stroke {
        for outcome in settle(fingers: fingers, sliding: 0, on: trackpad) {
            if case let .tap(tap, _) = outcome { return tap }
        }
        preconditionFailure("the engine settled no tap from a clean one")
    }

    static func refusal(travelling distance: Double) -> Stroke {
        for outcome in settle(fingers: 3, sliding: distance, on: 1) {
            if case let .refused(stroke, _) = outcome { return stroke }
        }
        preconditionFailure("the engine refused nothing from a slide")
    }

    private static func settle(fingers: Int, sliding distance: Double, on trackpad: Int) -> [Outcome] {
        var recogniser = Recogniser(thresholds: Thresholds())
        let touching: (Sample.Phase, Double) -> [Sample] = { phase, slid in
            (1 ... fingers).map {
                Sample(
                    touch: Touch(value: $0), trackpad: TrackpadNumber(value: trackpad),
                    position: Position(x: Double($0) * 20 + ($0 == 1 ? slid : 0), y: 20),
                    phase: phase, size: Size(millimetresWide: 156, high: 110)
                )
            }
        }
        _ = recogniser.read(touching(.down, 0), at: 0)
        _ = recogniser.read(touching(.down, distance), at: 0.030)
        // Both reads: the second collects whatever the lift left owed.
        return recogniser.read(touching(.lifted, distance), at: 0.070) + recogniser.read([], at: 0.2)
    }
}
