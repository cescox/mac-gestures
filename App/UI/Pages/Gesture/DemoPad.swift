import Foundation
// Scoped: `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Gesture
import struct Recognition.Point
import SwiftUI

/// The scripted `Pad`: performs a gesture on a loop, so a page can show what to do. It takes no
/// monitor, so a hand on the glass cannot disturb the loop. The loop is beats and waits, a few
/// wake-ups a second, not a clock.
struct DemoPad: View {
    let gesture: Gesture
    /// Read live so a change reaches a demonstration already on screen.
    let multiTapInterval: TimeInterval

    @State private var handIsUp = false
    /// The taps still ringing, newest last. Numbered from a count that never restarts, so a ring
    /// shed before a change of rhythm is never mistaken for the one after.
    @State private var shed: [Int] = []
    @State private var taps = 0

    var body: some View {
        let demo = Demo(gesture: gesture, multiTapInterval: multiTapInterval)
        // No guard: a demonstration shows the gesture; the guard is Tap Tuning's to show.
        return Pad(dots: dots(of: demo), rings: rings(of: demo), palmGuard: nil)
            .task(id: demo.performance) { await perform(demo.performance) }
    }

    private func dots(of demo: Demo) -> [Pad.Dot] {
        guard handIsUp else { return [] }
        // Every dot is the gesture's own: no membership to decide and no window, so nothing greys
        // or dims.
        return demo.positions.enumerated().map {
            Pad.Dot(id: $0.offset, at: $0.element, acknowledging: shed.last)
        }
    }

    private func rings(of demo: Demo) -> [Pad.Ring] {
        shed.flatMap { tap in
            demo.positions.enumerated().map {
                Pad.Ring(id: Shed(tap: tap, finger: $0.offset), at: $0.element)
            }
        }
    }

    /// Plays the performance until the view goes away or the rhythm changes. A hand already up
    /// stays up, so a change starts the beat under it; one not up must land first, or the pad posts
    /// one at full brightness having never arrived.
    private func perform(_ performance: [Demo.Beat]) async {
        var from = handIsUp ? 1 : 0
        while !Task.isCancelled {
            for beat in performance[from...] {
                play(beat.does)
                try? await Task.sleep(for: .seconds(beat.then))
                if Task.isCancelled { return }
            }
            from = 0
        }
    }

    private func play(_ move: Demo.Move) {
        switch move {
        case .land:
            handIsUp = true
        case .hold:
            break
        case .tap:
            shed.append(taps)
            taps += 1
        case .leave:
            handIsUp = false
            // Long dead by now, so this drops what nobody can see rather than cutting a flight
            // short.
            shed = []
        }
    }

    private struct Shed: Hashable {
        let tap: Int
        let finger: Int
    }
}

/// One gesture performed as a loop, written down as beats. No state, no clock.
/// The script says when, never what it looks like. The stillness after the tap is three times
/// the one before it; equal pauses read as a metronome.
/// Not `private`: the rhythm answers to an engine threshold, checkable only from outside both.
@MainActor
struct Demo {
    let gesture: Gesture
    let multiTapInterval: TimeInterval

    /// One beat: what the hand does, then how long the pad holds still. The wait belongs to the
    /// beat that opens it: the pause after the last tap is what makes the tap register.
    struct Beat: Equatable {
        let does: Move
        let then: TimeInterval
    }

    enum Move: Equatable {
        case land
        case hold
        case tap
        case leave
    }

    private static let settling: TimeInterval = 0.35
    /// How long the fingers stay after the last tap, and how long the pad is empty before the loop
    /// restarts.
    private static let holding: TimeInterval = 1.15
    private static let resting: TimeInterval = 0.93

    /// From one tap's start to the next. Derived from `multiTapInterval`, never macOS's own number:
    /// a rhythm the recogniser would refuse teaches a gesture that does not work. The fraction
    /// keeps it clear of the boundary.
    private var interval: TimeInterval { multiTapInterval * 0.8 }

    /// One whole loop, with no end: a demonstration that froze would look broken to a late arrival.
    /// The landing leads, so a hand already up can drop the first beat.
    var performance: [Beat] {
        switch gesture {
        case let .taps(_, count):
            [Beat(does: .land, then: Pad.fadeIn), Beat(does: .hold, then: Self.settling)]
                + (0 ..< count).map {
                    Beat(does: .tap, then: $0 == count - 1 ? Self.holding : interval)
                }
                + [Beat(does: .leave, then: Pad.fadeOut), Beat(does: .hold, then: Self.resting)]
        }
    }

    /// Where one tap's fingers sit. The pad answers in points from its centre; each axis is divided
    /// by its own length, since a `Point` is a fraction of an axis.
    var positions: [Point] {
        Pad.hand(fingers: gesture.fingers).map {
            Point(
                x: 0.5 + $0.dx / Pad.drawnSize.width,
                y: 0.5 + $0.dy / Pad.drawnSize.height)
        }
    }
}
