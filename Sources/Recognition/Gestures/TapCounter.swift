/// Counting taps: what each settled stroke came to, and when the count fires.
struct TapCounter {
    /// Kept when listening stops: its deadline needs no touch.
    private(set) var pending: PendingGesture?

    enum Answer {
        case strayed(at: Instant)
        /// `single` is the gesture it is at once with multiple taps off.
        case tapped(at: Instant, displaced: Gesture?, single: Gesture?)
    }

    /// Nil for a stroke that could never tap: naming its travel would answer every scroll as a
    /// failed tap. A count runs from the tap's own lift, so time spent settling comes out of it.
    mutating func judge(_ stroke: Stroke, by thresholds: Thresholds) -> Answer? {
        guard let lifted = stroke.lifted, stroke.canTap else { return nil }
        guard !stroke.strayed(past: thresholds.drift) else { return .strayed(at: lifted) }

        let single = Gesture.tap(fingers: stroke.fingers, count: 1)
        let displaced = pending?.gesture

        guard let multiTapInterval = thresholds.multiTapInterval else {
            pending = nil
            return .tapped(at: lifted, displaced: displaced, single: single)
        }

        let fires = lifted + multiTapInterval
        if let joined = pending?.joined(by: stroke, lifted: lifted, firing: fires) {
            pending = joined
            return .tapped(at: lifted, displaced: nil, single: nil)
        }
        pending = PendingGesture(gesture: single, trackpad: stroke.trackpad, fires: fires)
        return .tapped(at: lifted, displaced: displaced, single: nil)
    }

    /// Nil while a settling stroke that can tap and lifted by the deadline could still join it.
    /// One that cannot tap is not waited for: it may be kept as long as a hand rests.
    func deadline(settling: [Stroke]) -> Instant? {
        guard let pending else { return nil }
        let waits = settling.contains { stroke in
            guard let lifted = stroke.lifted else { return false }
            return stroke.canTap && lifted <= pending.fires
        }
        return waits ? nil : pending.fires
    }

    mutating func fire(by now: Instant, settling: [Stroke]) -> PendingGesture? {
        guard let due = deadline(settling: settling), due <= now else { return nil }
        defer { pending = nil }
        return pending
    }

    /// A swipe of fewer fingers than the run is part of the tapping hand, and one finger is
    /// pointing. A stray ends nothing: a run with one slipped tap is still one run.
    mutating func interrupt(by gesture: Gesture) -> Gesture? {
        guard let counted = pending?.gesture else { return nil }
        switch gesture.kind {
        case .click:
            break
        case .swipe:
            guard gesture.fingers > 1, gesture.fingers >= counted.fingers else { return nil }
        case .tap, .move:
            return nil
        }
        pending = nil
        return counted
    }
}
