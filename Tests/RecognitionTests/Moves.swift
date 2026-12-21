import Testing

import Recognition

/// A move a crossing began, as a suite reads it off the events: finger count, the id `began`
/// carries, and its slide.
struct Begun: Equatable {
    let fingers: Int
    let id: Stroke.ID
    let displacement: Displacement
    let since: Instant
}

struct Ended: Equatable {
    let fingers: Int
    let id: Stroke.ID
}

/// The moves under way, rebuilt from the events, in the order they began. Each starts from the
/// slide `began` carries and adds every `moved` step.
struct Moves {
    private struct Move {
        let id: Stroke.ID
        let fingers: Int
        var dx: Double
        var dy: Double
    }

    private var underWay: [Move] = []

    /// A step for a move never begun is the engine breaking its order, so it fails the test.
    mutating func absorb(_ events: [GestureEvent]) {
        for event in events {
            switch event {
            case let .began(gesture, stroke, by, _):
                underWay.append(
                    Move(
                        id: stroke.id, fingers: gesture.fingers,
                        dx: by.displacement.dx.value, dy: by.displacement.dy.value
                    )
                )
            case let .moved(_, id, by, _):
                guard let index = underWay.firstIndex(where: { $0.id == id }) else {
                    Issue.record("moved for a move never begun")
                    continue
                }
                underWay[index].dx += by.dx.value
                underWay[index].dy += by.dy.value
            case let .ended(_, id, _):
                underWay.removeAll { $0.id == id }
            case .tapped, .strayed, .clicked, .fired:
                break
            }
        }
    }

    var displacements: [Displacement] {
        underWay.map { Displacement(dx: Millimetres($0.dx), dy: Millimetres($0.dy)) }
    }
    var fingers: [Int] { underWay.map(\.fingers) }
    var ids: [Stroke.ID] { underWay.map(\.id) }
    var count: Int { underWay.count }
    var isEmpty: Bool { underWay.isEmpty }
}
