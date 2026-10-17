/// One thing the engine concluded, stamped with the instant it was reached, which is never
/// recoverable afterwards. Published in the order things happened.
public enum GestureEvent: Sendable {
    /// A clean tap, as it lifts; its gesture waits for the multi-tap interval.
    case tapped(Stroke, at: Instant)

    /// A tap a finger moved past the drift: the one refusal published, as it looks like nothing.
    case strayed(Stroke, at: Instant)

    /// A press, as its button comes up. Fingers, not a stroke: they can span trackpads.
    case clicked([Contact], at: Instant)

    case fired(Gesture, at: Instant)

    /// Carries the slide already made. Exactly one `ended` answers it, named by the stroke's id.
    case began(Gesture, Stroke, by: Displacement, at: Instant)

    /// A report with a finger gone moves nothing, so a dropout costs a step rather than a jump.
    case moved(Gesture, Stroke.ID, by: Displacement, at: Instant)

    /// At the first lift, or where the engine lost the hand.
    case ended(Gesture, Stroke.ID, at: Instant)

    public var fired: Gesture? {
        guard case let .fired(gesture, _) = self else { return nil }
        return gesture
    }

    public var at: Instant {
        switch self {
        case let .tapped(_, at), let .strayed(_, at), let .clicked(_, at), let .fired(_, at),
            let .began(_, _, _, at), let .moved(_, _, _, at), let .ended(_, _, at): at
        }
    }
}
