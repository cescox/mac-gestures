import Foundation
import Recognition
import SwiftUI

/// The pad beside onboarding's text, showing what the step is about.
struct OnboardingPad: View {
    let onboarding: Onboarding
    /// The step the sheet is drawing, which outlives `onboarding.step` while the sheet leaves.
    let step: Onboarding.Step

    /// The size the pad is shown at, beside a text column it should not outweigh.
    private static let shown = Pad.Glass(width: 240)

    private var isLive: Bool {
        step == .finish && onboarding.ending != .permissionMissing
    }

    var body: some View {
        pad
            .scaled(from: .demonstration, to: Self.shown)
            // Over the scaled pad, so the line is the size of the copy beside it.
            .overlay(alignment: .bottom) {
                if isLive {
                    FiredLine()
                        .padding(.bottom, 10)
                }
            }
    }

    @ViewBuilder private var pad: some View {
        if isLive {
            // No guard: a demonstration draws none.
            LivePad(palmGuard: nil, glass: .demonstration)
        } else {
            // One demonstration for every step, so the hand resting on one step is the one that
            // taps next.
            let (fingers, performing) = demonstration
            DemoPad(fingers: fingers, performing: performing)
        }
    }

    private var demonstration: (fingers: Int, performing: Recognition.Gesture?) {
        guard step == .middleClick else { return (3, nil) }
        let fingers = onboarding.middleClickFingers
        return (fingers, .tap(fingers: fingers, count: 1))
    }
}

/// The line along the live pad's bottom edge: the gesture that just fired, and what it did.
/// Every gesture the app offers gets one. Inside the glass, so a line appearing moves nothing;
/// it borrows `Readout`'s idle timeout, crossfade and check so the two behave alike.
private struct FiredLine: View {
    @Environment(GestureHistory.self) private var history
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
        .onGestureEvents(from: history) { $0.forEach(handle) }
        .task(id: heard) {
            guard fired != nil else { return }
            try? await Task.sleep(for: Readout.idleTimeout)
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: Readout.crossfades)) { fired = nil }
        }
    }

    /// A fired gesture the app offers puts its line up; a pointer move or a scroll is not an
    /// attempt.
    private func handle(_ event: GestureEvent) {
        guard let gesture = event.fired, OfferedGestures.fingerCounts.contains(gesture.fingers)
        else { return }
        fired = gesture
        heard = Date()
    }

    @ViewBuilder private func line(_ gesture: Recognition.Gesture) -> some View {
        switch boundActions.status(of: gesture) {
        case let .running(action)?:
            // One element, so the check is heard with the line it marks.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Image(systemName: Readout.check).foregroundStyle(.green)
                led(from: gesture, to: action.name)
            }
            .accessibilityElement(children: .combine)
        case let .withheld(by: option)?:
            led(from: gesture, to: option.name).foregroundStyle(.secondary)
        case nil, .hidden?:
            Text(gesture.name)
                .accessibilityLabel(Self.spoken(gesture))
                .foregroundStyle(.secondary)
        }
    }

    /// A gesture and what it led to: drawn with the arrow, and said in words, as a screen reader
    /// names an arrow rather than reading it as one.
    private func led(from gesture: Recognition.Gesture, to effect: String) -> some View {
        Text(Separator.drawn(gesture.name, then: effect))
            .accessibilityLabel(Separator.spoken(Self.spoken(gesture), then: effect))
    }

    /// The gesture as the pad demonstrating it is said: "Three Fingers, 1 Tap".
    private static func spoken(_ gesture: Recognition.Gesture) -> String {
        Separator.spoken(Recognition.Gesture.title(fingers: gesture.fingers), gesture.shortName)
    }
}
