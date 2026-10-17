import Testing

import Recognition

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
    private var leaving: [(trackpad: Int, touch: Touch)] = []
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
            let lifted = up(
                touch, at: position ?? left.position, on: trackpad, size: size(on: trackpad)
            )
            leaving.append((trackpad, lifted))
        }
    }

    /// An empty report names no trackpad and lifts nothing, as a trackpad with nothing on it sends.
    mutating func report(on trackpad: Int = 1) -> [Touch] {
        let stillDown = touching.filter { $0.trackpad == trackpad }.map {
            down($0.touch, at: $0.position, on: trackpad, size: size(on: trackpad))
        }
        let lifted = leaving.filter { $0.trackpad == trackpad }.map(\.touch)
        leaving.removeAll { $0.trackpad == trackpad }
        return stillDown + lifted
    }

    private func index(of touch: Int, on trackpad: Int) -> Int? {
        touching.firstIndex { $0.touch == touch && $0.trackpad == trackpad }
    }

    private func hasLiftWaiting(_ touch: Int, on trackpad: Int) -> Bool {
        leaving.contains { $0.trackpad == trackpad && $0.touch.identity == AnyHashable(touch) }
    }

    private func size(on trackpad: Int) -> Size {
        sizes[trackpad] ?? corpusSize
    }
}
