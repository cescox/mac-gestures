import Foundation

/// Given what the stream reported and a time, says what happened. No clock, no run loop, no I/O.
/// One door in: settle whatever fell due at this time, then take whatever arrived. What is on the
/// trackpads is the `Glass`'s to keep; this fires each swipe, decides what each settled stroke was
/// and what count of taps it reached, and at the button's release whether a press was a click.
public struct Recogniser {
    /// A touch reported gone and back within this is one contact, not two.
    public static let dropoutInterval = Glass.dropoutInterval

    /// How far a hidden contact's touch may come back from and still be that contact.
    public static let fingerSpacing = Glass.fingerSpacing

    /// What is on the trackpads, and the rules for keeping it.
    private var trackpads: Glass

    /// The latest time any read has carried. Time must not run backwards, or passed deadlines
    /// re-arm.
    private var latest: Instant?

    /// The press under way that `released(at:)` answers. Nil with the button up, or for a hand too
    /// small to click.
    private var press: HeldPress?

    /// The gesture being counted, and the instant it fires. Never started while multiple taps are
    /// off.
    public private(set) var pending: PendingGesture?

    public init(thresholds: Thresholds) {
        trackpads = Glass(thresholds: thresholds)
    }

    private var thresholds: Thresholds { trackpads.thresholds }

    // MARK: - The one door

    /// Takes what the stream reported at `time` and answers with everything that settled: what was
    /// owed, then swipes the report carried past a crossing, then what it completed. An empty read
    /// is time passing; reading early or twice is harmless.
    public mutating func read(_ samples: [Sample], at time: Instant) -> [Outcome] {
        let now = noEarlierThanLatest(time)
        latest = now

        let owed = everythingOwed(by: now)
        // A swipe's direction is the way the centroid had gone at the crossing, never revised: the
        // person has already seen the action happen.
        let swipes = trackpads.take(samples, at: now).map {
            Outcome.fired(.swipe(fingers: $0.fingers, $0.displacement.direction), at: now)
        }
        if let held = press, !held.slid, trackpads.movedTogether(since: held.hand) {
            press?.slid = true
        }
        return owed + swipes + everythingOwed(by: now)
    }

    /// Settles every deadline due by `now`, in a loop: settling can create the next, already
    /// overdue.
    private mutating func everythingOwed(by now: Instant) -> [Outcome] {
        var outcomes: [Outcome] = []
        while let due = nextRead, due <= now {
            outcomes += trackpads.settle(by: due).flatMap { judge($0) }
            if let pending, due >= pending.fires, !isHeldBack(pending) {
                outcomes += fire(at: pending.fires)
            }
        }
        return outcomes
    }

    /// Applies to strokes already in flight: membership is recomputed from the glass on every read.
    public mutating func set(thresholds: Thresholds) {
        trackpads.thresholds = thresholds
    }

    /// Told that a trackpad left at `time`, without being told which. The glass waits a dropout
    /// interval for the others to report, then forgets what the silent one held; `nextRead` names
    /// that moment.
    public mutating func trackpadLeft(at time: Instant) {
        trackpads.trackpadLeft(at: noEarlierThanLatest(time))
    }

    private func noEarlierThanLatest(_ time: Instant) -> Instant {
        latest.map { max($0, time) } ?? time
    }

    /// Told that the trackpad was pressed at `time`: a hand of a click's finger count is never a
    /// tap, and any other hand is left as it was. Answers nothing and moves no deadline.
    public mutating func pressed(at time: Instant) {
        press = nil
        guard let hand, Gesture.clickFingerCounts.contains(hand.fingers) else { return }
        trackpads.mark(hand, \.clicked)
        press = HeldPress(hand: hand, at: noEarlierThanLatest(time))
    }

    /// Told that the press's button came up at `time`: the click, unless the hand slid past the
    /// drift while it was held. Decided here, not at the press: nothing earlier can say it will not
    /// slide. The slide is read on every report and kept, since the fingers lift before the button
    /// comes up.
    public mutating func released(at time: Instant) -> [Outcome] {
        defer { press = nil }
        guard let press, !press.slid else { return [] }
        return [.fired(.click(fingers: press.hand.fingers), at: noEarlierThanLatest(time))]
    }

    private struct HeldPress {
        /// The hand as it was when the button went down, which the slide is measured from.
        let hand: Stroke
        let at: Instant
        var slid = false
    }

    /// The hand on the glass as of the last read, or nil with nothing down. A press that arrives as
    /// the fingers land is judged by the hand before them.
    public var hand: Stroke? {
        latest.flatMap(trackpads.hand(at:))
    }

    /// Drops every stroke on the glass without judging one, for when the numbers it is keyed on
    /// have been dropped: judging would read a resting hand as a clean tap. The gesture being
    /// counted is kept.
    public mutating func forgetTheGlass() {
        press = nil
        trackpads = Glass(thresholds: thresholds)
    }

    // MARK: - The readings

    /// Every stroke the engine has not concluded has left, each with the instant its window closes.
    /// Wider than the contacts still down: a hidden or dropped one is held open for its touch to
    /// return. As of the last read, never live: a caller may hold a dropped contact one report too
    /// long.
    public var glass: [Stroke] {
        latest.map(trackpads.stillThere(at:)) ?? []
    }

    /// When to come back: the earliest of a stroke settling, the sweep after a trackpad leaves, and
    /// the counted gesture firing. Nil when none is owed. A stroke still down asks for nothing; its
    /// lift will.
    public var nextRead: Instant? {
        let firing = pending.flatMap { isHeldBack($0) ? nil : $0.fires }
        return [trackpads.nextDeadline, firing].compactMap { $0 }.min()
    }

    // MARK: - Deciding at lift

    /// What a settled stroke turns out to be. Whether it could ever tap is asked first; one that
    /// could not publishes nothing, since anything drawing a contact has already shown that. Travel
    /// is then the one refusal published, and only where it is the whole reason it failed. The
    /// multiple-taps switch is read in `count` alone.
    private mutating func judge(_ stroke: Stroke) -> [Outcome] {
        guard let lifted = stroke.lifted, stroke.canTap else { return [] }
        guard !stroke.strayed(past: thresholds.drift) else {
            return [.refused(stroke, at: lifted)]
        }
        return count(stroke, lifted: lifted)
    }

    /// Answers an accepted tap: the count it displaced first, because it ended first, then the tap.
    /// With multiple taps on it joins the count or starts one, counted from its own lift so
    /// settling time comes out of the wait; `PendingGesture` decides whether it joins. With them
    /// off it is a gesture of one tap at once, and nothing is left counting.
    private mutating func count(_ tap: Stroke, lifted: Instant) -> [Outcome] {
        let accepted = Outcome.accepted(tap, at: lifted)
        let single = Gesture.taps(fingers: tap.fingers, count: 1)

        guard thresholds.isMultiTapOn else {
            return fire(at: lifted) + [accepted, .fired(single, at: lifted)]
        }

        let fires = lifted + thresholds.multiTapInterval
        if let joined = pending?.joined(by: tap, lifted: lifted, firing: fires) {
            pending = joined
            return [accepted]
        }

        let displaced = fire(at: lifted)
        pending = PendingGesture(gesture: single, trackpad: tap.trackpad, fires: fires)
        return displaced + [accepted]
    }

    /// A stroke still settling whose last lift is at or before the deadline could still be the
    /// joining tap, so the count waits. Anything still down cannot be, and nor can one that can
    /// never tap.
    private func isHeldBack(_ pending: PendingGesture) -> Bool {
        trackpads.strokes.contains { stroke in
            guard let lifted = stroke.lifted else { return false }
            return stroke.canTap && lifted <= pending.fires
        }
    }

    /// Fires what is being counted, stamped at the instant that settled it.
    private mutating func fire(at instant: Instant) -> [Outcome] {
        guard let firing = pending else { return [] }
        pending = nil
        return [.fired(firing.gesture, at: instant)]
    }
}
