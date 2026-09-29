import Foundation
// Scoped: `SwiftUI` declares a `Gesture` of its own.
import enum Recognition.Gesture
import SwiftUI

/// The scripted `Pad`: performs a gesture on a loop, or rests the page's fingers if given none.
struct DemoPad: View {
    let fingers: Int
    let performing: Gesture?
    /// Read live so a change reaches a demonstration already on screen.
    let multiTapInterval: TimeInterval
    var isPaused = false

    /// What the pad shows: the last beat played, so a new script can start under fingers already
    /// there.
    @State private var dots: [Pad.Dot] = []

    /// How long a new performance waits, while something is shown. A pointer crossing rows asks at
    /// every row; each ask restarts the wait, so the hand changes once, when the pointer settles.
    private static let pointerSettles: TimeInterval = 0.25

    /// The glass a demonstration is drawn on. A swipe carries the hand `reach` of the width and the
    /// pad clips at its edge, so the hand, a dot and that reach must all fit inside it. Not
    /// `private`: a live pad drawn beside a demonstration reads it.
    static let glass = Pad.Glass(width: 280)

    /// How far a swipe carries the fingers, as a share of the glass's width. A starting point.
    private static let reach: CGFloat = 0.2

    /// How far apart neighbouring fingertips are drawn. A starting point.
    private static let fingertipDistance: CGFloat = 50

    /// How far the thumb hangs below the middle pair of fingertips. A starting point.
    private static let thumbDrop: CGFloat = 95

    private var demo: Demo {
        Demo(
            performing: performing, multiTapInterval: multiTapInterval,
            stage: Self.glass.stage(
                fingers: fingers, spacing: Self.fingertipDistance, thumbDrop: Self.thumbDrop,
                reach: Self.reach))
    }

    var body: some View {
        let demo = demo
        Pad(dots: dots, palmGuard: nil, glass: Self.glass)
            // Said, never drawn: the same fact for somebody who cannot see the hand.
            .accessibilityElement()
            .accessibilityLabel(spoken)
            // An element with no role reads as unknown, which Apple's audit reports.
            .accessibilityAddTraits(.isImage)
            // A handle for UI tests; the name changes with the gesture. Safe here because the pad
            // is one element: an identifier on a SwiftUI view renames every descendant leaf.
            .accessibilityIdentifier("demoPad")
            .task(id: Playing(performance: demo.performance, isPaused: isPaused)) {
                guard !isPaused else {
                    dots = []
                    return
                }
                if !dots.isEmpty {
                    try? await Task.sleep(for: .seconds(Self.pointerSettles))
                    if Task.isCancelled { return }
                }
                await play(demo.firstPass(from: dots))
                while !Task.isCancelled, demo.loops {
                    await play(demo.performance)
                }
            }
    }

    private struct Playing: Equatable {
        let performance: [Demo.Beat]
        let isPaused: Bool
    }

    private func play(_ beats: [Demo.Beat]) async {
        for beat in beats {
            dots = beat.dots
            try? await Task.sleep(for: .seconds(beat.then))
            if Task.isCancelled { return }
        }
    }

    private var spoken: String {
        Separator.spoken(
            Gesture.title(fingers: fingers), performing?.shortName ?? Self.spokenWhileResting)
    }

    private static let spokenWhileResting = String(
        localized: "Resting",
        comment: """
            What VoiceOver reads for the pad on a gesture page while the fingers rest on the glass \
            and nothing is performed, as the second half of "Three Fingers, Resting". Never drawn \
            on screen.
            """)
}
