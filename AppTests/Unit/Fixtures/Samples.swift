import Recognition

/// One touch as the stream would report it, all on the same spot: nothing that reads these cares
/// where a finger is.
enum Samples {
    static func down(_ touch: Int, on trackpad: Int = 1) -> Sample {
        sample(touch, on: trackpad, .down)
    }

    static func lifted(_ touch: Int, on trackpad: Int = 1) -> Sample {
        sample(touch, on: trackpad, .lifted)
    }

    private static func sample(_ touch: Int, on trackpad: Int, _ phase: Sample.Phase) -> Sample {
        Sample(
            touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
            position: Position(x: 10, y: 10), phase: phase, size: .anyTrackpad)
    }
}

extension Size {
    /// The one size every trackpad in these suites is, where the size is not what is being tested.
    static let anyTrackpad = Size(millimetresWide: 156, high: 110)
}
