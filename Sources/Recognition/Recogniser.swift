import Foundation

/// The engine: trackpad events in, gesture events out. No clock, no run loop, no I/O. Both
/// `read(_:at:)` and `advance(to:)` settle what was already owed first, so the order of gesture
/// events is structural.
public struct Recogniser {
    /// A touch reported gone and back within this is one contact, not two.
    public static let dropoutInterval = Glass.dropoutInterval

    /// How far a hidden contact's touch may come back from and still be that contact.
    public static let fingerSpacing = Glass.fingerSpacing

    private var glass: Glass

    private var tapCounter = TapCounter()

    private var lasting = LastingGestures()

    public init(thresholds: Thresholds) {
        glass = Glass(thresholds: thresholds)
    }

    private var thresholds: Thresholds { glass.thresholds }

    // MARK: - What it is told

    public mutating func read(_ event: TrackpadEvent, at time: Instant) -> [GestureEvent] {
        let now = noEarlierThanLatest(time)
        let owed = everythingOwed(by: now)
        let changes = glass.read(event, at: now)
        let stepped = stepped(by: event, at: now)
        let concluded = answer(changes)
        return owed + stepped + concluded + everythingOwed(by: now)
    }

    /// Call after the glass has taken the report in, so `follow` reads the fingers as they stand.
    private mutating func stepped(by event: TrackpadEvent, at now: Instant) -> [GestureEvent] {
        guard case .touches = event else { return [] }
        return lasting.step(following: glass, at: now)
    }

    /// Calling early or twice is harmless.
    public mutating func advance(to time: Instant) -> [GestureEvent] {
        let now = noEarlierThanLatest(time)
        let owed = everythingOwed(by: now)
        // Then the glass is brought to now: it settles nothing, but publishes as of this call.
        return glass.now == now ? owed : owed + settle(by: now)
    }

    /// Ends every move under way: its crossing was judged by the old drift.
    public mutating func set(thresholds: Thresholds) -> [GestureEvent] {
        glass.set(thresholds)
        guard let latest = glass.now else { return [] }
        return lasting.endAll(at: latest)
    }

    /// Time never runs backwards here: a deadline already passed would re-arm, and a lift be
    /// stamped before its landing.
    private func noEarlierThanLatest(_ time: Instant) -> Instant {
        glass.now.map { max($0, time) } ?? time
    }

    // MARK: - The order of gesture events

    /// A loop: settling a tap starts a count that a long silence may already have run out. Leaves
    /// the glass where the last deadline put it: bringing it on to `now` only republishes it, work
    /// the next read repeats at once.
    private mutating func everythingOwed(by now: Instant) -> [GestureEvent] {
        var events: [GestureEvent] = []
        while let due = deadline, due <= now {
            events += settle(by: due)
        }
        return events
    }

    /// Moves end first, while the glass still keeps their fingers.
    private mutating func settle(by due: Instant) -> [GestureEvent] {
        lasting.end(by: due, following: glass)
            + answer(glass.advance(to: due))
            + fired(tapCounter.fire(by: due, settling: glass.settling))
    }

    /// A swipe's direction is never revised: the person has seen it happen. A count that a swipe
    /// or click ends fires first, so gestures go out in the order the hand made them.
    private mutating func answer(_ changes: [Glass.Change]) -> [GestureEvent] {
        changes.flatMap { change -> [GestureEvent] in
            switch change {
            case let .crossed(strokes, hands, at):
                let swipes = strokes.map { Gesture.swipe(fingers: $0.fingers, $0.displacement.direction) }
                return swipes.flatMap { countInterrupted(by: $0, at: at) }
                    + hands.flatMap { lasting.begin($0, at: at) } + swipes.map { .fired($0, at: at) }
            case let .released(fingers, held, at):
                let click = Gesture.click(fingers: fingers)
                return countInterrupted(by: click, at: at)
                    + (held.isEmpty ? [] : [.clicked(held, at: at)]) + [.fired(click, at: at)]
            case let .settled(stroke):
                return settled(stroke)
            }
        }
    }

    private mutating func countInterrupted(by gesture: Gesture, at instant: Instant) -> [GestureEvent] {
        fired(tapCounter.interrupt(by: gesture), at: instant)
    }

    private mutating func settled(_ stroke: Stroke) -> [GestureEvent] {
        switch tapCounter.judge(stroke, by: thresholds) {
        case nil:
            []
        case let .strayed(at):
            [.strayed(stroke, at: at)]
        case let .tapped(at, displaced, single):
            fired(displaced, at: at) + [.tapped(stroke, at: at)] + fired(single, at: at)
        }
    }

    private func fired(_ gesture: Gesture?, at instant: Instant) -> [GestureEvent] {
        gesture.map { [.fired($0, at: instant)] } ?? []
    }

    private func fired(_ count: PendingGesture?) -> [GestureEvent] {
        count.map { [.fired($0.gesture, at: $0.fires)] } ?? []
    }

    // MARK: - What it publishes

    /// As of the last call, never live: a dropped contact can outstay its window until the next.
    public var strokes: [Stroke] {
        glass.strokes
    }

    /// Remembered after its stroke has left `strokes`: what tells a pad the hand came back.
    public func lastLanding(on trackpad: TrackpadNumber) -> Instant? {
        glass.lastLanding(on: trackpad)
    }

    /// Kept when listening stops: its deadline needs no touch.
    public var pending: PendingGesture? {
        tapCounter.pending
    }

    /// What the event filter claims by. Never every touch: a resting thumb is no part of it.
    public var fingersDown: Int {
        glass.fingersDown
    }

    /// When to call `advance(to:)`, or nil when nothing is owed.
    public var deadline: Instant? {
        [glass.deadline, tapCounter.deadline(settling: glass.settling),
         lasting.deadline(following: glass)].compactMap { $0 }.min()
    }
}
