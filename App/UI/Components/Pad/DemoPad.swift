import Foundation
// Scoped: `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import struct Recognition.Point
import SwiftUI

/// The scripted `Pad`: performs a gesture on a loop, or rests the page's fingers if given none.
/// Given several, it performs them in turn, each to its end before the next lands.
struct DemoPad: View {
    private let fingers: Int
    private let performing: [Gesture]
    private let isPaused: Bool

    init(fingers: Int, performing: Gesture?, isPaused: Bool = false) {
        self.fingers = fingers
        self.performing = performing.map { [$0] } ?? []
        self.isPaused = isPaused
    }

    init(performingInTurn gestures: [Gesture]) {
        fingers = gestures.first?.fingers ?? OfferedGestures.fingerCounts[0]
        performing = gestures
        isPaused = false
    }

    /// Whose Tap speed a tap is performed at: the user's own, read live so a change reaches a
    /// demonstration on screen. Never a `RecognitionSettings()` of its own, or the rhythm shown
    /// drifts from the one the engine judges by.
    @Environment(SettingsStore.self) private var settingsStore

    /// What the pad shows: the last beat played, so a new script can start under fingers already
    /// there.
    @State private var dots: [Pad.Dot] = []
    @State private var acknowledgements: [Pad.Acknowledgement] = []
    @State private var isOutOfSight = false

    /// How long a new performance waits, while something is shown. A pointer crossing rows asks at
    /// every row; each ask restarts the wait, so the hand changes once, when the pointer settles.
    private static let pointerSettles: TimeInterval = 0.25

    /// How far a swipe carries the fingers, as a share of the glass's width. Hand and reach must
    /// fit the glass together.
    private static let reach: CGFloat = 0.2

    /// How far apart neighbouring fingertips are drawn. A starting point.
    private static let fingertipDistance: CGFloat = 50

    /// How far the thumb hangs below the middle pair of fingertips. A starting point.
    private static let thumbDrop: CGFloat = 95

    /// One script per gesture, each on a hand of its own finger count; one resting hand for none.
    private var demos: [Demo] {
        let gestures: [Gesture?] = performing.isEmpty ? [nil] : performing
        return gestures.map { gesture in
            Demo(
                performing: gesture,
                multiTapInterval: settingsStore.settings.recognition.multiTapInterval,
                stage: Demo.Stage(
                    on: .demonstration, fingers: gesture?.fingers ?? fingers,
                    spacing: Self.fingertipDistance, thumbDrop: Self.thumbDrop, reach: Self.reach))
        }
    }

    var body: some View {
        let demos = demos
        // Every script ends with the hand lifted, so one plays on from another without a jump.
        let performance = demos.flatMap(\.performance)
        Pad(dots: dots, acknowledgements: acknowledgements, palmGuard: nil, glass: .demonstration)
            // Said, never drawn: the same fact for somebody who cannot see the hand.
            .accessibilityElement()
            .accessibilityLabel(spoken)
            // An element with no role reads as unknown, which Apple's audit reports.
            .accessibilityAddTraits(.isImage)
            // A handle for UI tests; the name changes with the gesture. Safe here because the pad
            // is one element: an identifier on a SwiftUI view renames every descendant leaf.
            .accessibilityIdentifier("demoPad")
            .onWindowVisibilityChange { isOutOfSight = !$0 }
            .task(id: Playing(performance: performance, isPaused: isPaused || isOutOfSight)) {
                guard !isPaused, !isOutOfSight else {
                    dots = []
                    acknowledgements = []
                    return
                }
                if !dots.isEmpty {
                    try? await Task.sleep(for: .seconds(Self.pointerSettles))
                    if Task.isCancelled { return }
                }
                await play(demos[0].firstPass(from: dots) + demos.dropFirst().flatMap(\.performance))
                while !Task.isCancelled, demos[0].loops {
                    await play(performance)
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
            if beat.strikes {
                let now = Date()
                acknowledgements.removeAll { !$0.isRunning(at: now) }
                acknowledgements.append(Pad.Acknowledgement(
                    members: beat.dots.map { Pad.Acknowledgement.Member(id: $0.id, at: $0.at) },
                    heard: now))
            }
            try? await Task.sleep(for: .seconds(beat.then))
            if Task.isCancelled { return }
        }
    }

    private var spoken: String {
        guard performing.count < 2 else { return Self.spokenPerformingInTurn }
        return Separator.spoken(
            Gesture.title(fingers: fingers), performing.first?.shortName ?? Self.spokenWhileResting)
    }

    private static let spokenPerformingInTurn = String(
        localized: "A hand performing gestures, one after another",
        comment: """
            What VoiceOver reads for the pad on onboarding's welcome, where a hand performs \
            several gestures in turn. Never drawn on screen.
            """)

    private static let spokenWhileResting = String(
        localized: "Resting",
        comment: """
            What VoiceOver reads for the pad on a gesture page while the fingers rest on the glass \
            and nothing is performed, as the second half of "Three Fingers, Resting". Never drawn \
            on screen.
            """)
}

extension Demo.Stage {
    /// The stage a script for this many fingers performs on. `spacing` and `thumbDrop` are in
    /// points; `reach` is a share of the glass's width.
    init(on glass: Pad.Glass, fingers: Int, spacing: CGFloat, thumbDrop: CGFloat, reach: CGFloat) {
        let size = glass.size
        let hand = HandDiagram.fingertips(of: fingers, spacing: spacing, thumbDrop: thumbDrop)
        self.init(
            fingertips: hand.map { Point(x: 0.5 + $0.dx / size.width, y: 0.5 + $0.dy / size.height) },
            reach: Reach(across: reach, up: reach * size.width / size.height),
            arrival: Pad.arrival, departure: Pad.departure, press: Pad.Dot.press,
            travel: Pad.Travel.duration, lap: Pad.Travel.lap)
    }
}
