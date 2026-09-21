import Recognition

/// How a suite states what the stream reported, runs the engine dry, and reads what it answered.

extension Recogniser {
    /// Everything still owed once the stream stops. Not on the engine, because nothing in the
    /// running app ever stops.
    mutating func everythingStillOwed() -> [Outcome] {
        var outcomes: [Outcome] = []
        while let due = nextRead { outcomes += read([], at: due) }
        return outcomes
    }
}

extension [Outcome] {
    var taps: [Stroke] {
        compactMap { if case let .accepted(tap, _) = $0 { tap } else { nil } }
    }

    var fired: [Gesture] {
        compactMap { if case let .fired(gesture, _) = $0 { gesture } else { nil } }
    }

    var refused: [Stroke] {
        compactMap { if case let .refused(stroke, _) = $0 { stroke } else { nil } }
    }

    var instants: [Instant] {
        map {
            switch $0 {
            case let .fired(_, at): at
            case let .accepted(_, at): at
            case let .refused(_, at): at
            }
        }
    }

    /// Everything but one-finger swipes: a guarded contact is of no stroke but its own.
    var withoutLoneSwipes: [Outcome] {
        filter { if case .fired(.swipe(fingers: 1, _), _) = $0 { false } else { true } }
    }
}

extension [Stroke] {
    var contacts: [Contact] { flatMap(\.contacts) }
}

extension [Gesture] {
    var taps: [Gesture] { filter { $0.kind == .taps } }

    var swipes: [Gesture] { filter { $0.kind == .swipe } }
}

/// The trackpad the corpus was recorded on, the default for every authored touch.
let corpusSize = Size(millimetresWide: 156, high: 110)

/// Well clear of the palm guard.
let middleOfTheGlass = Position(x: 78, y: 55)

extension Position {
    func moved(by way: Displacement, times: Double = 1) -> Position {
        Position(x: x + way.dx.value * times, y: y + way.dy.value * times)
    }
}

/// What the stream is saying, so a suite names the change and this carries the rest.
///
/// One call is one whole report: a touch left out of it reads as a lift, so authoring touch by
/// touch would pin the engine against a stream that does not exist.
struct Reporting {
    private struct Touching {
        let touch: Int
        let trackpad: Int
        var position: Position
    }

    private var touching: [Touching] = []
    private let sizes: [Int: Size]

    init(sizes: [Int: Size] = [:]) {
        self.sizes = sizes
    }

    private func size(on trackpad: Int) -> Size {
        sizes[trackpad] ?? corpusSize
    }

    mutating func lands(
        _ touches: Int..., at position: Position = middleOfTheGlass, on trackpad: Int = 1
    ) -> [Sample] {
        for touch in touches {
            if let index = index(of: touch, on: trackpad) {
                touching[index].position = position
            } else {
                touching.append(Touching(touch: touch, trackpad: trackpad, position: position))
            }
        }
        return report()
    }

    mutating func lifts(
        _ touches: Int..., at position: Position? = nil, on trackpad: Int = 1
    ) -> [Sample] {
        var leaving: [Sample] = []
        for touch in touches {
            guard let index = index(of: touch, on: trackpad) else { continue }
            let left = touching.remove(at: index)
            leaving.append(Sample(
                touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
                position: position ?? left.position, phase: .lifted, size: size(on: trackpad)
            ))
        }
        return report() + leaving
    }

    private func index(of touch: Int, on trackpad: Int) -> Int? {
        touching.firstIndex { $0.touch == touch && $0.trackpad == trackpad }
    }

    private func report() -> [Sample] {
        touching.map {
            Sample(
                touch: Touch(value: $0.touch), trackpad: TrackpadNumber(value: $0.trackpad),
                position: $0.position, phase: .down, size: size(on: $0.trackpad)
            )
        }
    }
}
