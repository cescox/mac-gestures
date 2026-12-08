import struct Recognition.Gesture
import SwiftUI

/// Onboarding's first step: what the app is, and that the gestures macOS already uses stay with
/// macOS — the first thing people ask of a gesture app. The pad performs gestures in general, not
/// the one the next steps suggest.
struct WelcomeStep: View {
    let onboarding: Onboarding

    private static var title: String {
        String(
            localized: "Welcome to \(Bundle.main.name)",
            comment: "Heading of onboarding's first step, on the app's first launch. %@ is the app's name.")
    }

    var body: some View {
        StepLayout(onboarding: onboarding, title: Self.title, message: Self.message) {
            DemoPad(performingInTurn: Self.gestures)
                .scaled(from: .demonstration, to: Pad.Glass(width: 260))
        } buttons: {
            Button(Self.getStarted) { onboarding.next() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    private static let message = String(
        localized: """
            Choose what your trackpad's gestures do. The ones your Mac already uses keep working \
            as they do.
            """,
        comment: """
            The paragraph under onboarding's welcome: what the app is, in the person's terms. The \
            second sentence answers the first question people ask of a gesture app: gestures \
            macOS already has, such as Mission Control's, keep doing what macOS does.
            """)

    /// A few of each kind, so the welcome is about gestures in general, not the one offered next.
    private static let gestures: [Gesture] = [
        .tap(fingers: 3, count: 1), .swipe(fingers: 4, .left), .tap(fingers: 3, count: 2),
        .swipe(fingers: 3, .up), .click(fingers: 3),
    ]

    private static let getStarted = String(
        localized: "Get Started",
        comment: "Default button on onboarding's welcome: moves on to the next step.")
}
