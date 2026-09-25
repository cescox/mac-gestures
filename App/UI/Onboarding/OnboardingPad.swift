import Foundation
import Recognition
import SwiftUI

/// The pad beside onboarding's text: three fingers resting while the app can see nothing, the
/// offered tap on the middle-click step, the fingers themselves on the finish step. Drawn at the
/// Gesture pages' glass and scaled as a whole, so its dots keep their proportion to the glass.
struct OnboardingPad: View {
    let onboarding: Onboarding
    /// The step the sheet is drawing, which outlives `onboarding.step` while the sheet leaves.
    let step: Onboarding.Step

    /// Whose Tap speed a pad that performs a tap goes at: the user's own.
    @Environment(SettingsStore.self) private var settingsStore

    /// The size the pad is shown at, beside a text column it should not outweigh.
    private static let shown = Pad.Glass(width: 240)

    private var isLive: Bool {
        step == .finish && onboarding.ending != .permissionMissing
    }

    var body: some View {
        let drawn = DemoPad.glass
        pad(drawn)
            .frame(width: drawn.size.width, height: drawn.size.height)
            .scaleEffect(Self.shown.width / drawn.width)
            .frame(width: Self.shown.size.width, height: Self.shown.size.height)
            // Over the scaled pad, so the line is the size of the copy beside it.
            .overlay(alignment: .bottom) {
                if isLive {
                    FiredLine()
                        .padding(.bottom, 10)
                }
            }
    }

    @ViewBuilder private func pad(_ glass: Pad.Glass) -> some View {
        let multiTapInterval = settingsStore.settings.thresholds.multiTapInterval
        if isLive {
            // No guard: a demonstration draws none.
            LivePad(palmGuard: nil, glass: glass)
        } else {
            // One demonstration for every step, so the hand resting on one step is the one that
            // taps next.
            let (fingers, performing) = demonstration
            DemoPad(fingers: fingers, performing: performing, multiTapInterval: multiTapInterval)
        }
    }

    private var demonstration: (fingers: Int, performing: Recognition.Gesture?) {
        guard step == .middleClick else { return (3, nil) }
        let fingers = onboarding.middleClickFingers
        return (fingers, .taps(fingers: fingers, count: 1))
    }
}

/// The line along the live pad's bottom edge: the gesture that just fired, and what it did. Every
/// gesture the app offers gets one. Inside the glass, so a line appearing moves nothing; it stands
/// and fades as Tuning's readout does.
private struct FiredLine: View {
    @Environment(Outcomes.self) private var outcomes
    @Environment(BoundActions.self) private var boundActions

    @State private var fired: Recognition.Gesture?
    /// When the last gesture fired: each one restarts the wait.
    @State private var heard = Date()

    var body: some View {
        Group {
            if let fired { line(fired) }
        }
        .font(.callout)
        .lineLimit(1)
        .onChange(of: outcomes.count) {
            // Only the gestures the app offers: a pointer moved or a page scrolled is not an
            // attempt.
            guard case let .fired(gesture, _) = outcomes.latest,
                OfferedGestures.fingerCounts.contains(gesture.fingers)
            else { return }
            fired = gesture
            heard = Date()
        }
        .task(id: heard) {
            guard fired != nil else { return }
            try? await Task.sleep(for: Readout.idleTimeout)
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: Readout.crossfades)) { fired = nil }
        }
    }

    @ViewBuilder private func line(_ gesture: Recognition.Gesture) -> some View {
        switch boundActions.status(of: gesture) {
        case let .running(action)?:
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: Readout.check).foregroundStyle(.green)
                Text(Self.arrow(gesture.name, OfferedActions.name(of: action)))
            }
        case let .withheld(by: option)?:
            Text(Self.arrow(gesture.name, option.name)).foregroundStyle(.secondary)
        case nil, .hidden?:
            Text(gesture.name).foregroundStyle(.secondary)
        }
    }

    /// A gesture and what answered it: "3 Fingers · 1 Tap → Middle Click".
    private static func arrow(_ cause: String, _ effect: String) -> String {
        String(
            localized: "\(cause) → \(effect)",
            comment: """
                The line along the bottom of onboarding's pad after a gesture fires, as "3 Fingers \
                · 1 Tap → Middle Click". The first value is the gesture; the second is the action \
                the app ran, or the macOS setting that took the gesture instead. Both arrive already \
                worded, so only the arrow is yours.
                """)
    }
}
