import Testing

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

    var instants: [Instant] { map(\.at) }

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

let brush = Position(x: 120, y: 2)

extension Thresholds {
    static var guarded: Self { Self().guarded }

    static var singles: Self { Self().singles }

    var guarded: Self {
        var thresholds = self
        thresholds.isPalmGuardOn = true
        return thresholds
    }

    var singles: Self {
        var thresholds = self
        thresholds.isMultiTapOn = false
        return thresholds
    }
}

extension Position {
    static func + (start: Self, way: Displacement) -> Self {
        Self(x: start.x + way.dx.value, y: start.y + way.dy.value)
    }
}

extension Displacement {
    static func * (way: Self, times: Double) -> Self {
        Self(dx: Millimetres(way.dx.value * times), dy: Millimetres(way.dy.value * times))
    }
}

/// What the stream is saying, so a suite names each change and this writes the reports.
///
/// A report naming one of three fingers is one no trackpad sends, and the engine reads absence as a
/// lift. So a change is recorded, and `report(on:)` answers with one trackpad's whole report: every
/// touch still down there and every lift recorded there since its last report.
///
/// Touches land in the middle of a `corpusSize` trackpad unless a call or `sizes` says otherwise.
/// A lift stated by omission is never written here; a suite that needs one uses `down` and `up`.
struct Reporting {
    private struct Touching {
        let touch: Int
        let trackpad: Int
        var position: Position
    }

    private var touching: [Touching] = []
    private var leaving: [(trackpad: Int, sample: Sample)] = []
    private let sizes: [Int: Size]

    init(sizes: [Int: Size] = [:]) {
        self.sizes = sizes
    }

    mutating func lands(
        _ touches: Int..., at position: Position = middleOfTheGlass, on trackpad: Int = 1
    ) {
        for touch in touches {
            guard index(of: touch, on: trackpad) == nil else {
                Issue.record("touch \(touch) is already down, so it moves rather than lands")
                continue
            }
            guard !hasLiftWaiting(touch, on: trackpad) else {
                Issue.record("touch \(touch) lifted since the last report, so it cannot land before one")
                continue
            }
            touching.append(Touching(touch: touch, trackpad: trackpad, position: position))
        }
    }

    mutating func moves(_ touches: Int..., to position: Position, on trackpad: Int = 1) {
        for touch in touches {
            guard let index = index(of: touch, on: trackpad) else {
                Issue.record("touch \(touch) is not down, so it lands rather than moves")
                continue
            }
            touching[index].position = position
        }
    }

    /// At `position`, or where each was last reported.
    mutating func lifts(_ touches: Int..., at position: Position? = nil, on trackpad: Int = 1) {
        for touch in touches {
            guard let index = index(of: touch, on: trackpad) else {
                Issue.record("touch \(touch) is not down, so it cannot lift")
                continue
            }
            let left = touching.remove(at: index)
            let sample = up(
                touch, at: position ?? left.position, on: trackpad, size: size(on: trackpad)
            )
            leaving.append((trackpad, sample))
        }
    }

    /// A report with nothing down and nothing lifted is empty, which the engine reads as time
    /// passing.
    mutating func report(on trackpad: Int = 1) -> [Sample] {
        let stillDown = touching.filter { $0.trackpad == trackpad }.map {
            down($0.touch, at: $0.position, on: trackpad, size: size(on: trackpad))
        }
        let lifted = leaving.filter { $0.trackpad == trackpad }.map(\.sample)
        leaving.removeAll { $0.trackpad == trackpad }
        return stillDown + lifted
    }

    private func index(of touch: Int, on trackpad: Int) -> Int? {
        touching.firstIndex { $0.touch == touch && $0.trackpad == trackpad }
    }

    private func hasLiftWaiting(_ touch: Int, on trackpad: Int) -> Bool {
        leaving.contains { $0.trackpad == trackpad && $0.sample.touch == Touch(value: touch) }
    }

    private func size(on trackpad: Int) -> Size {
        sizes[trackpad] ?? corpusSize
    }
}

/// A touch reported down, stated literally, for a suite where what a report leaves out is the
/// point.
func down(
    _ touch: Int, at position: Position = middleOfTheGlass, on trackpad: Int = 1,
    size: Size = corpusSize
) -> Sample {
    sample(touch, .down, at: position, on: trackpad, size: size)
}

func up(
    _ touch: Int, at position: Position = middleOfTheGlass, on trackpad: Int = 1,
    size: Size = corpusSize
) -> Sample {
    sample(touch, .lifted, at: position, on: trackpad, size: size)
}

private func sample(
    _ touch: Int, _ phase: Sample.Phase, at position: Position, on trackpad: Int, size: Size
) -> Sample {
    Sample(
        touch: Touch(value: touch), trackpad: TrackpadNumber(value: trackpad),
        position: position, phase: phase, size: size
    )
}

/// Whole taps, one line each. A fresh touch number per finger, as the stream gives: a reused number
/// would bring the dropout merge into tests not about it.
struct Tapping {
    private var last = 0

    /// Nothing here is discardable: a clear pad settles its tap in the very read that lifts it.
    mutating func tap(
        _ fingers: Int, landing: Instant, lifting: Instant, on trackpad: Int = 1,
        through recogniser: inout Recogniser
    ) -> [Outcome] {
        let touches = (0 ..< fingers).map { _ -> Int in
            last += 1
            return last
        }
        return recogniser.read(touches.map { down($0, on: trackpad) }, at: landing)
            + recogniser.read(touches.map { up($0, on: trackpad) }, at: lifting)
    }
}
