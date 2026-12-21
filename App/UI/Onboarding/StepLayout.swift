import SwiftUI

/// The shape every step of onboarding fills, the same on every step so the window never changes
/// size: a picture in a lit box, a title and the message under it, whatever the step adds, then
/// how far through it is and its buttons. Every step has a way on among its buttons.
struct StepLayout<Picture: View, Content: View, Buttons: View>: View {
    let onboarding: Onboarding
    let title: String
    let message: String
    @ViewBuilder let picture: Picture
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(spacing: 0) {
            PictureBox { picture }
                // Gives way before the window would grow, which counts the titlebar twice.
                .frame(minHeight: 200, idealHeight: 260, maxHeight: 260)
                .layoutPriority(1)
                .padding(.horizontal, 12)
                // Below the titlebar, so the close button never sits on the picture.
                .padding(.top, 34)
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.semibold)
                Text(message)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
                content
                    .padding(.top, 14)
                Spacer(minLength: 0)
                if onboarding.steps.count > 1 {
                    ProgressBars(steps: onboarding.steps, step: onboarding.step)
                        .padding(.bottom, 14)
                }
                HStack(spacing: 10) {
                    if onboarding.hasStepBefore {
                        BackButton { onboarding.back() }
                    }
                    Spacer()
                    buttons
                }
                .controlSize(.large)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 32)
            .padding(.top, 24)
            .padding(.bottom, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .navigationTitle(title)
        // Up under the transparent titlebar: the inset above the picture is the titlebar's room.
        .ignoresSafeArea()
        // A ring only once Tab is pressed: drawn at first, it lands on the first control of a
        // window nobody has typed into.
        .focusEffectDisabled()
    }
}

extension StepLayout where Content == EmptyView {
    /// A step that adds nothing under its message.
    init(
        onboarding: Onboarding, title: String, message: String,
        @ViewBuilder picture: () -> Picture, @ViewBuilder buttons: () -> Buttons
    ) {
        self.init(
            onboarding: onboarding, title: title, message: message, picture: picture,
            content: { EmptyView() }, buttons: buttons)
    }
}

/// The lit box a step's picture sits in.
private struct PictureBox<Picture: View>: View {
    @ViewBuilder let picture: Picture

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        ZStack {
            shape.fill(Color.accentColor.opacity(0.07))
            shape.fill(RadialGradient(
                colors: [Color.accentColor.opacity(0.13), .clear],
                center: .top, startRadius: 0, endRadius: 320))
            picture
        }
    }
}

private struct BackButton: View {
    let action: () -> Void

    var body: some View {
        Button(Self.title, action: action)
    }

    private static let title = String(
        localized: "Back",
        comment: "Button at the bottom left of onboarding that returns to the step before.")
}

private struct ProgressBars: View {
    let steps: [Onboarding.Step]
    let step: Onboarding.Step?

    var body: some View {
        let current = step.flatMap(steps.firstIndex) ?? 0
        HStack(spacing: 6) {
            ForEach(steps.indices, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                    .frame(width: 28, height: 4)
            }
        }
        // A progress indicator to VoiceOver: bars with no role read as unknown, and as text
        // they are held to the contrast of words, which the steps not yet reached never meet.
        .accessibilityRepresentation {
            ProgressView(value: Double(current + 1), total: Double(steps.count)) {
                Text(Self.spoken(step: current + 1, of: steps.count))
            }
        }
    }

    private static func spoken(step: Int, of count: Int) -> String {
        String(
            localized: "Step \(step) of \(count)",
            comment: """
                What VoiceOver reads for the row of short bars at the bottom of onboarding, which \
                shows how far through its steps it is. The first value is the step showing, the \
                second how many there are. Never drawn on screen.
                """)
    }
}
