import Foundation
import Recognition
import Trackpads
// Scoped: `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// The scripted `Pad`: performs a gesture on a loop, so a page can show what to do. It takes no
/// monitor, so a hand on the glass cannot disturb the loop.
struct DemoPad: View {
    let gesture: Gesture
    /// Read live so a change reaches a demonstration already on screen.
    let multiTapInterval: TimeInterval

    /// A copy, so it and the clock change in one update: reading `gesture` directly draws a frame
    /// of the new rhythm against the old elapsed time.
    @State private var showing: Gesture
    @State private var startedAt = Date()

    init(gesture: Gesture, multiTapInterval: TimeInterval) {
        self.gesture = gesture
        self.multiTapInterval = multiTapInterval
        _showing = State(initialValue: gesture)
    }

    var body: some View {
        Pad {
            Demo(gesture: showing, multiTapInterval: multiTapInterval)
                .moment(at: max(0, $0.timeIntervalSince(startedAt)))
        }
        .onChange(of: gesture) { _, gesture in show(gesture) }
    }

    /// Brings the performance up to `gesture`, deciding how far into its loop to start. A hand
    /// already up stays up, so a change of rhythm starts the beat under it; a hand not up must
    /// land, or the pad posts one at full brightness having never arrived.
    private func show(_ gesture: Gesture) {
        let keeping = Demo(gesture: showing, multiTapInterval: multiTapInterval)
            .handIsUp(at: Date().timeIntervalSince(startedAt))
        showing = gesture
        startedAt = Date(timeIntervalSinceNow: keeping ? -Pad.fadeIn : 0)
    }
}

/// One gesture performed as a loop: elapsed seconds in, the moment `Pad` draws out. No state.
/// The script says when, never what it looks like. The stillness after the tap is three times
/// the one before it; equal pauses read as a metronome.
/// Not `private`: the rhythm answers to an engine threshold, checkable only from outside both.
@MainActor
struct Demo {
    let gesture: Gesture
    let multiTapInterval: TimeInterval

    private static let settling: TimeInterval = 0.35
    /// How long the fingers stay after the last tap, and how long the pad is empty before the loop
    /// restarts.
    private static let holding: TimeInterval = 1.15
    private static let resting: TimeInterval = 0.93

    /// From one tap's start to the next. Derived from `multiTapInterval`, never macOS's own number:
    /// a rhythm the recogniser would refuse teaches a gesture that does not work. The fraction
    /// keeps it clear of the boundary.
    private var interval: TimeInterval { multiTapInterval * 0.8 }

    /// When the first tap's squash begins: after arrival, plus a stillness so it reads as
    /// deliberate.
    private static var firstTap: TimeInterval { Pad.fadeIn + settling }
    private func start(ofTap index: Int) -> TimeInterval {
        Self.firstTap + TimeInterval(index) * interval
    }
    private var lastTap: TimeInterval { start(ofTap: gesture.taps - 1) }
    private var leavingStart: TimeInterval { lastTap + Self.holding }
    /// One whole loop, with no end: a demonstration that froze would look broken to a late arrival.
    private var cycle: TimeInterval { leavingStart + Pad.fadeOut + Self.resting }

    func handIsUp(at elapsed: TimeInterval) -> Bool {
        let t = elapsed.truncatingRemainder(dividingBy: cycle)
        return t >= Pad.fadeIn && t < leavingStart
    }

    /// What `Pad` draws at `elapsed`. One presence and one tap age serve every finger: they land,
    /// tap and leave together.
    func moment(at elapsed: TimeInterval) -> Pad.Moment {
        let t = elapsed.truncatingRemainder(dividingBy: cycle)
        let positions = Self.positions(fingers: gesture.fingers)

        // The fingers stay on the glass through the taps and leave once; the pad owns how long the
        // fade takes.
        let presence: Pad.Moment.Dot.Presence = t < leavingStart
            ? .landed(since: t)
            : .lifted(since: t - leavingStart, after: leavingStart)
        // Every dot is the gesture's own: no membership to decide and no window, so nothing greys
        // or dims.
        let dots = positions.map {
            Pad.Moment.Dot(
                position: $0, presence: presence, tapAge: tapAge(at: t),
                membership: .member(closesIn: .infinity))
        }

        // Every tap fired so far, however old, unlike the dots, which speak for the newest; how
        // long a tap is worth drawing is the pad's bound.
        let taps = (0..<gesture.taps).compactMap { index -> Pad.Moment.Tap? in
            let age = t - start(ofTap: index)
            guard age >= 0 else { return nil }
            return Pad.Moment.Tap(positions: positions, age: age)
        }

        // No trackpad in particular: a demonstration must not change with the hardware plugged in.
        return Pad.Moment(dots: dots, taps: taps, proportions: nil)
    }

    /// How long ago the newest tap started, nil before the first. Unbounded: the pad bounds a tap's
    /// age.
    private func tapAge(at t: TimeInterval) -> TimeInterval? {
        (0..<gesture.taps).map(start(ofTap:)).last { $0 <= t }.map { t - $0 }
    }

    /// Where one tap's fingers sit: the hand `HandDiagram` draws, at this pad's size.
    /// `Pad.handWidth` sizes both axes, then each offset is divided by its own axis: a `Point` is a
    /// fraction of an axis, not a distance.
    private static func positions(fingers: Int) -> [Point] {
        HandDiagram(fingers: fingers).fingertips.map {
            Point(
                x: 0.5 + $0.dx * Pad.handWidth / Pad.drawnSize.width,
                y: 0.5 + $0.dy * Pad.handWidth / Pad.drawnSize.height)
        }
    }
}
