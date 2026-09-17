import Foundation

/// Given what the stream reported and a time, says what happened. No clock, no run loop, no I/O.
/// One door in: settle whatever fell due at this time, then take whatever arrived. What is on the
/// trackpads is the `Glass`'s to keep; this decides what each stroke was.
public struct Recogniser {
    /// What is on the trackpads, and the rules for keeping it.
    private var trackpads: Glass

    /// The latest time any read has carried. Time must not run backwards, or passed deadlines
    /// re-arm.
    private var latest: Instant?

    /// The gesture being counted, and the instant it fires. Never started while multiple taps are
    /// off.
    public private(set) var pending: PendingGesture?

    public init(thresholds: Thresholds) {
        trackpads = Glass(thresholds: thresholds)
    }

    private var thresholds: Thresholds { trackpads.thresholds }

    // MARK: - The one door

    /// Takes what the stream reported at `time`, and answers with everything that settled. An empty
    /// read is time passing; reading early or twice is harmless.
    public mutating func read(_ samples: [Sample], at time: Instant) -> [Outcome] {
        let now = latest.map { max($0, time) } ?? time
        latest = now

        let owed = everythingOwed(by: now)
        trackpads.take(samples, at: now)
        return owed + everythingOwed(by: now)
    }

    /// Settles every deadline due by `now`, in a loop: settling can create the next, already
    /// overdue.
    private mutating func everythingOwed(by now: Instant) -> [Outcome] {
        var outcomes: [Outcome] = []
        while let due = nextRead, due <= now { outcomes += settle(at: due) }
        return outcomes
    }

    /// Applies to strokes already in flight: membership is recomputed from the glass on every read.
    public mutating func set(thresholds: Thresholds) {
        trackpads.thresholds = thresholds
    }

    // MARK: - The readings

    /// Every contact the engine has not concluded has left, each told when its stroke stops being
    /// able to tap. As of the last read, never live: a caller may hold a dropped contact one report
    /// too long.
    public var glass: [Contact] {
        latest.map(trackpads.onTheGlass(at:)) ?? []
    }

    /// When to come back: the earlier of the next stroke settling and the counted gesture firing.
    /// Nil when nothing is owed. A stroke still down asks for nothing; its lift will.
    public var nextRead: Instant? {
        var due = trackpads.strokes.compactMap(settles)
        if let pending, !isHeldBack(pending) { due.append(pending.fires) }
        return due.min()
    }

    // MARK: - Deciding

    /// Whether a member can never tap. Such a stroke holds nothing back and is kept a dropout
    /// interval past its lift for its touch to reopen.
    private func canNeverTap(_ stroke: Stroke) -> Bool {
        stroke.contacts.contains(where: trackpads.canNeverTap)
    }

    /// When that stroke settles: its last lift, plus the dropout interval only while a member could
    /// still flicker back. One that can never tap is kept a dropout interval past its own lift,
    /// never another's. A hidden one waits while a younger contact is down on its trackpad. It
    /// settles no earlier than an outlived contact that returned with it and left with it.
    private func settles(_ stroke: Stroke) -> Instant? {
        guard let lastLift = stroke.lifted else { return nil }
        if canNeverTap(stroke) {
            // Members sit in the order opened, so the first is what "younger" is measured from.
            let first = stroke.contacts[0]
            let youngerDown = trackpads.contacts.contains { trackpads.isYounger($0, than: first) }
            if stroke.hidden, youngerDown { return nil }
            return lastLift + Glass.dropoutInterval
        }
        var due = mayFlickerBack(stroke) ? lastLift + Glass.dropoutInterval : lastLift
        for other in trackpads.strokes
        where canNeverTap(other) && other.contacts.contains(where: { returnedWith($0, stroke) }) {
            // `returnedWith` needs the contact's lift, so `other` has ended and has one.
            due = max(due, settles(other) ?? other.lifted! + Glass.dropoutInterval)
        }
        return due
    }

    /// Whether that outlived contact's touch came back as this stroke landed and left as it lifted:
    /// the shape of a member. Its touch staying gone a dropout interval decides, so the stroke
    /// waits for it.
    private func returnedWith(_ contact: Contact, _ stroke: Stroke) -> Bool {
        guard let landedAgain = contact.landedAgain, let lifted = contact.lifted,
            let lastLift = stroke.lifted
        else { return false }
        return stroke.contacts.contains { abs($0.landed - landedAgain) <= thresholds.togetherInterval }
            && abs(lifted - lastLift) <= thresholds.togetherInterval
    }

    /// Whether a member of that ended stroke could yet come back as a flicker rather than a new
    /// landing: a companion is still down, or it is a lone contact and anything is. One that lifted
    /// whole cannot flicker: a thumb lifts between a run's taps for less than a dropout interval,
    /// and read as a flicker it would make every later tap count one finger short.
    private func mayFlickerBack(_ stroke: Stroke) -> Bool {
        let companionDown = trackpads.contacts.contains { other in
            other.lifted == nil && stroke.contacts.contains { trackpads.landedTogether($0, other) }
        }
        return companionDown || stroke.fingers == 1 && trackpads.contacts.contains { $0.lifted == nil }
    }

    /// Judges every stroke settled by `now`, in the order they finished. First, outlived contacts
    /// whose touch never came back: one that landed and left with a tap was a finger of that hand,
    /// and is read back as a landing.
    private mutating func settle(at now: Instant) -> [Outcome] {
        let strokes = trackpads.strokes
        for stroke in strokes where canNeverTap(stroke) {
            guard let due = settles(stroke), due <= now else { continue }
            for contact in stroke.contacts
            where contact.landedAgain != nil
                && strokes.contains(where: { !canNeverTap($0) && returnedWith(contact, $0) }) {
                trackpads.readBack(contact)
            }
        }
        // Every stroke here has ended: `settles` answers nil for one still down.
        let done = trackpads.strokes.filter { stroke in settles(stroke).map { $0 <= now } ?? false }
        let ready = done.sorted { $0.lifted! < $1.lifted! }
        trackpads.remove(ready)

        var outcomes = ready.flatMap { judge($0) }
        if let pending, now >= pending.fires, !isHeldBack(pending) {
            outcomes += fire(at: pending.fires)
        }
        return outcomes
    }

    /// What a settled stroke turns out to be. Whether it could ever tap is asked first; one that
    /// could not publishes nothing, since anything drawing a contact has already shown that. Travel
    /// is then the one refusal published, and only where it is the whole reason it failed. The
    /// multiple-taps switch is read in `count` alone.
    private mutating func judge(_ stroke: Stroke) -> [Outcome] {
        guard let lifted = stroke.lifted, let duration = stroke.duration,
            !stroke.contacts.contains(where: trackpads.landedInTheGuard),
            duration <= thresholds.durationCap
        else { return [] }
        guard stroke.travel <= thresholds.travelCap else {
            return [.refused(stroke, at: lifted)]
        }
        return count(stroke, lifted: lifted)
    }

    /// Answers an accepted tap: the count it displaced first, because it ended first, then the tap.
    /// With multiple taps on it joins the count or starts one, counted from its own lift; taps join
    /// only if finger count and trackpad match. With them off it is a gesture of one tap at once,
    /// and a count under way is displaced even by a tap that would have joined it.
    private mutating func count(_ tap: Stroke, lifted: Instant) -> [Outcome] {
        let accepted = Outcome.tap(tap, at: lifted)
        let single = Gesture.taps(fingers: tap.fingers, count: 1)

        guard thresholds.isMultiTapOn else {
            return fire(at: lifted) + [accepted, .fired(single, at: lifted)]
        }

        let fires = lifted + thresholds.multiTapInterval
        if let counted = pending, counted.joins(tap, lifted: lifted),
            case let .taps(_, count) = counted.gesture {
            pending = PendingGesture(
                gesture: .taps(fingers: tap.fingers, count: count + 1),
                trackpad: tap.trackpad, fires: fires
            )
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
            return !canNeverTap(stroke) && lifted <= pending.fires
        }
    }

    /// Fires what is being counted, stamped at the instant that settled it.
    private mutating func fire(at instant: Instant) -> [Outcome] {
        guard let firing = pending else { return [] }
        pending = nil
        return [.fired(firing.gesture, at: instant)]
    }
}
