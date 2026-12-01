import AppKit
import SwiftUI

/// Onboarding, as a sheet over the window: the step's text on the left, the pad on the right.
/// A sheet blocks the pages behind it without disabling anything. A step gives way to the next
/// in one movement over `advancing`: text, pad and the sheet's height together.
struct OnboardingSheet: View {
    let onboarding: Onboarding
    let fit: (CGFloat) -> Void

    /// Wide enough that a step's paragraph breaks into three or four lines rather than one long
    /// one.
    private static let textWidth: CGFloat = 360

    /// How long a step takes to give way to the next.
    static let advancing: TimeInterval = 0.25

    /// How far the text slides as a step gives way. A starting point.
    private static let slide: CGFloat = 75

    private static let sliding = AnyTransition.asymmetric(
        insertion: .offset(x: slide).combined(with: .opacity),
        removal: .offset(x: -slide).combined(with: .opacity))

    /// What VoiceOver calls the sheet: the showing step's title, or nil once onboarding has ended.
    static func spoken(for onboarding: Onboarding) -> String? {
        switch onboarding.step {
        case .permission: PermissionStep.title(isOwed: onboarding.isOwed)
        case .middleClick: MiddleClickStep.title(onboarding)
        case .finish: FinishStep.title(onboarding.ending)
        case nil: nil
        }
    }

    /// The step shown last, drawn once onboarding has ended: the hosting view sizes the window to
    /// what it shows, so an empty sheet would shrink to nothing before its fade began.
    @State private var last: Onboarding.Step?

    var body: some View {
        if let step = onboarding.step ?? last {
            // Centred, as the sheet is in its window from macOS 26: the pad holds still as the text
            // resizes.
            HStack(alignment: .center, spacing: 28) {
                VStack(alignment: .leading, spacing: 0) {
                    if onboarding.steps.count > 1 {
                        Progress(steps: onboarding.steps, step: step)
                            .padding(.bottom, 16)
                    }
                    StepStack(showing: step) {
                        content(of: step)
                            .id(step)
                            .layoutValue(key: StepStack.Shown.self, value: step)
                            .transition(Self.sliding)
                    }
                    // On the steps alone: animating the whole column would glide it while the bars
                    // above jumped. Carried by the step change, not the transition, which moved
                    // only the fade.
                    .animation(.easeInOut(duration: Self.advancing), value: step)
                }
                .frame(width: Self.textWidth, alignment: .topLeading)
                // Over the text, so the step coming in slides out from under it.
                OnboardingPad(onboarding: onboarding, step: step)
                    .zIndex(1)
            }
            .multilineTextAlignment(.leading)
            .padding(28)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fit($0) }
            .onChange(of: step, initial: true) { last = step }
        }
    }

    @ViewBuilder private func content(of step: Onboarding.Step) -> some View {
        switch step {
        case .permission: PermissionStep(onboarding: onboarding)
        case .middleClick: MiddleClickStep(onboarding: onboarding)
        case .finish: FinishStep(onboarding: onboarding)
        }
    }
}

extension OnboardingSheet {
    /// Raises `onboarding` over `window` and takes it down when onboarding ends. A window already
    /// showing a sheet is left as it is. The sheet's height is `fit`'s to set, not the hosting
    /// controller's, which would take a new height at once while the step was still moving.
    static func raise(_ onboarding: Onboarding, over window: Window) {
        guard let parent = window.window, parent.attachedSheet == nil else { return }
        // Filled in once the sheet exists; a height reported before then is the one it is made
        // with.
        weak var content: SheetContent?
        let host = window.host(OnboardingSheet(onboarding: onboarding) { height in
            if let content, let sheet = content.view.window { fit(sheet, content, to: height) }
        })
        host.sizingOptions = []
        let natural = host.sizeThatFits(in: NSSize(width: CGFloat.infinity, height: .infinity))
        let made = SheetContent(host, size: natural)
        content = made
        parent.beginSheet(NSWindow(contentViewController: made))

        onEveryChange(host) { host in
            // Read before anything that can return early, so the watch is armed whatever AppKit
            // answers.
            let spoken = OnboardingSheet.spoken(for: onboarding)
            // A sheet no longer attached has already ended: the grant and Set Up Later can land
            // together.
            guard let sheet = host.view.window, let parent = sheet.sheetParent else { return }
            guard let spoken else { return parent.endSheet(sheet) }
            // On the hosting view, which VoiceOver lands on; otherwise the sheet reads as having
            // nothing to say. Renamed as the step changes.
            host.view.setAccessibilityLabel(spoken)
        }
    }

    /// Gives `sheet` a content height of `height`, over `advancing` on the curve SwiftUI's
    /// `easeInOut` draws, so the sheet and its content move as one. From macOS 26 the sheet stays
    /// centred whatever it is asked, and grows from its middle.
    private static func fit(_ sheet: NSWindow, _ content: SheetContent, to height: CGFloat) {
        content.setHeight(height)
        let width = sheet.contentRect(forFrameRect: sheet.frame).width
        let rect = NSRect(x: 0, y: 0, width: width, height: height)
        var frame = sheet.frameRect(forContentRect: rect)
        frame.origin = NSPoint(x: sheet.frame.minX, y: sheet.frame.maxY - frame.height)
        guard frame != sheet.frame else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = advancing
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            sheet.animator().setFrame(frame, display: true)
        }
    }
}

/// Holds the SwiftUI content at its own height, centred as SwiftUI would place it, while the sheet's
/// window animates around it. Resized with the window instead, the content would be laid out again
/// on every frame of the movement, which a slow Mac cannot keep up with.
private final class SheetContent: NSViewController {
    private let host: NSViewController
    private let size: NSSize

    init(_ host: NSViewController, size: NSSize) {
        self.host = host
        self.size = size
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func loadView() {
        view = NSView(frame: NSRect(origin: .zero, size: size))
        addChild(host)
        host.view.frame = view.bounds
        host.view.autoresizingMask = [.width, .minYMargin, .maxYMargin]
        view.addSubview(host.view)
    }

    /// Set at once, before the window moves: what a growing window uncovers is already laid out,
    /// and what a shrinking one still shows is drawn past the content's edge until it is covered.
    func setHeight(_ height: CGFloat) {
        let gap = view.bounds.height - height
        host.view.frame = NSRect(x: 0, y: gap / 2, width: view.bounds.width, height: height)
    }
}

/// The steps in one place, sized to the one showing. Not a `ZStack`: while one step gives way
/// both are laid out, and a stack sized to the larger would hold the old height, then shrink.
private struct StepStack: Layout {
    let showing: Onboarding.Step

    struct Shown: LayoutValueKey {
        static let defaultValue: Onboarding.Step? = nil
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let shown = subviews.first { $0[Shown.self] == showing } ?? subviews.first
        return shown?.sizeThatFits(proposal) ?? .zero
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        for subview in subviews {
            subview.place(
                at: bounds.origin, anchor: .topLeading,
                proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

private struct Progress: View {
    let steps: [Onboarding.Step]
    let step: Onboarding.Step

    var body: some View {
        let current = steps.firstIndex(of: step) ?? 0
        HStack(spacing: 6) {
            ForEach(steps.indices, id: \.self) { index in
                Capsule()
                    .fill(.quaternary)
                    // Over the empty bar, so the fill fades in on its own clock.
                    .overlay {
                        if index <= current {
                            Capsule()
                                .fill(.tint)
                                .transition(
                                    .opacity.animation(
                                        .easeInOut(duration: OnboardingSheet.advancing)))
                        }
                    }
                    .frame(width: 28, height: 4)
            }
        }
        // One element: bars with no role reach VoiceOver as unknown, which Apple's audit reports.
        .accessibilityElement()
        .accessibilityLabel(Self.spoken(step: current + 1, of: steps.count))
        .accessibilityAddTraits(.isStaticText)
    }

    private static func spoken(step: Int, of count: Int) -> String {
        String(
            localized: "Step \(step) of \(count)",
            comment: """
                What VoiceOver reads for the row of short bars at the top of onboarding, which \
                shows how far through its steps it is. The first value is the step showing, the \
                second how many there are. Never drawn on screen.
                """)
    }
}
