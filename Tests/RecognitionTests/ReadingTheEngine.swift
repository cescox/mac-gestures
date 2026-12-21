import Testing

import Recognition

/// How a suite states what the stream reported, runs the engine dry, and reads what it answered.

extension Recogniser {
    mutating func read(_ touches: [Touch], at time: Instant) -> [GestureEvent] {
        read(.touches(touches), at: time)
    }

    /// Everything still owed once the stream stops. Not on the engine, because nothing in the
    /// running app ever stops.
    mutating func everythingStillOwed() -> [GestureEvent] {
        var events: [GestureEvent] = []
        while let due = deadline { events += advance(to: due) }
        return events
    }
}

extension [GestureEvent] {
    var tapped: [Stroke] {
        compactMap { if case let .tapped(tap, _) = $0 { tap } else { nil } }
    }

    var fired: [Gesture] {
        compactMap { if case let .fired(gesture, _) = $0 { gesture } else { nil } }
    }

    var clicked: [[Contact]] {
        compactMap { if case let .clicked(fingers, _) = $0 { fingers } else { nil } }
    }

    var strayed: [Stroke] {
        compactMap { if case let .strayed(stroke, _) = $0 { stroke } else { nil } }
    }

    var instants: [Instant] { map(\.at) }

    var begun: [Begun] {
        compactMap {
            if case let .began(gesture, stroke, by, _) = $0 {
                Begun(
                    fingers: gesture.fingers, id: stroke.id, displacement: by.displacement,
                    since: by.since
                )
            } else { nil }
        }
    }

    var ended: [Ended] {
        compactMap {
            if case let .ended(gesture, id, _) = $0 { Ended(fingers: gesture.fingers, id: id) }
            else { nil }
        }
    }

    var steps: [Displacement] {
        compactMap { if case let .moved(_, _, by, _) = $0 { by } else { nil } }
    }

    var endings: [Instant] {
        compactMap { if case let .ended(_, _, at) = $0 { at } else { nil } }
    }

    /// For a suite about what the same crossing fires: a swipe begins a move it does not care
    /// about.
    var withoutMoves: [GestureEvent] {
        filter { event in
            switch event {
            case .began, .moved, .ended: false
            case .tapped, .strayed, .clicked, .fired: true
            }
        }
    }

    /// A lone contact is the one stroke the palm guard can silence, and a move is read at the
    /// report rate, so never the same run to run.
    var withoutLoneSwipes: [GestureEvent] {
        withoutMoves.filter { event in
            guard case let .fired(gesture, _) = event, case .swipe = gesture.kind else { return true }
            return gesture.fingers != 1
        }
    }
}

extension [Stroke] {
    var contacts: [Contact] { flatMap(\.contacts) }

    var held: Set<Contact.ID> { Set(contacts.filter(\.held).map(\.id)) }
}

extension [Contact] {
    func with(_ id: Contact.ID?) -> Contact? {
        first { $0.id == id }
    }
}

extension [Gesture] {
    var taps: [Gesture] { filter { if case .tap = $0.kind { true } else { false } } }

    var swipes: [Gesture] { filter { if case .swipe = $0.kind { true } else { false } } }
}

extension Press {
    static let left = Press(button: 0, clicks: 1, flags: 0)
}

/// The trackpad the corpus was recorded on, the default for every authored touch.
let corpusSize = Size(millimetresWide: 156, high: 110)

/// Well clear of the palm guard.
let middleOfTheGlass = Position(x: 78, y: 55)

let pastTheDrift = middleOfTheGlass + Displacement(dx: 10, dy: 0)

let brush = Position(x: 120, y: 2)

let thumb = Position(x: 20, y: 10)

/// A touch given back at the very spot it ended is the trackpad reporting it again, so a finger
/// that really leaves lands beside it.
let nudge = Displacement(dx: 1, dy: 0)

let palm = Position(x: 130, y: 20)

extension Thresholds {
    static var guarded: Self { Self().guarded }

    static var singles: Self { Self().singles }

    static let shippedPalmGuard = Thresholds().palmGuard!

    static let shippedMultiTapInterval = Thresholds().multiTapInterval!

    var guarded: Self {
        var thresholds = self
        thresholds.palmGuard = Self.shippedPalmGuard
        return thresholds
    }

    var singles: Self {
        var thresholds = self
        thresholds.multiTapInterval = nil
        return thresholds
    }
}

extension Displacement {
    static func * (way: Self, times: Double) -> Self {
        Self(dx: Millimetres(way.dx.value * times), dy: Millimetres(way.dy.value * times))
    }
}

/// A touch reported down, for a suite that writes each report whole because what a report leaves
/// out is its point. Always beginning: the engine lands a touch only if it begins.
func down(
    _ touch: Int, at position: Position = middleOfTheGlass, on trackpad: Int = 1,
    size: Size = corpusSize
) -> Touch {
    reported(touch, .began, at: position, on: trackpad, size: size)
}

func up(
    _ touch: Int, at position: Position = middleOfTheGlass, on trackpad: Int = 1,
    size: Size = corpusSize
) -> Touch {
    reported(touch, .ended, at: position, on: trackpad, size: size)
}

/// The stream reports a point normalised to the trackpad, so the position is stated as one.
private func reported(
    _ touch: Int, _ phase: Touch.Phase, at position: Position, on trackpad: Int, size: Size
) -> Touch {
    Touch(
        identity: touch, trackpad: trackpad, point: size.point(of: position), phase: phase,
        size: size
    )
}
