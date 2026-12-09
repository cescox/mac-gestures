import AppKit
import SwiftUI

/// Onboarding in a window of its own, one size on every step, so nothing moves but what a step
/// shows. It closes itself when onboarding ends; closed early, onboarding stays owed.
@MainActor
final class OnboardingWindow: NSWindowController {
    static let size = NSSize(width: 520, height: 600)

    private let whenClosed: @MainActor () -> Void

    /// `chooseActions` opens the settings window at a gesture page, as the last step offers.
    init(
        _ onboarding: Onboarding, over assembly: Assembly,
        chooseActions: @escaping @MainActor (Int) -> Void,
        whenClosed: @escaping @MainActor () -> Void
    ) {
        self.whenClosed = whenClosed
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        // Released on close, the window would be freed under a controller still holding it.
        window.isReleasedWhenClosed = false
        // It neither resizes nor has anything to minimise to: the close button alone.
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        // The handle UI tests find it by.
        window.setAccessibilityIdentifier("onboarding")

        let host = NSHostingController(
            rootView: ShownStep(onboarding: onboarding, chooseActions: chooseActions)
                .environment(assembly))
        // Or the hosting controller would size the window to each step.
        host.sizingOptions = []
        // The step's heading names the window, for VoiceOver and the Window menu.
        host.sceneBridgingOptions = [.title]
        window.contentViewController = host
        window.setContentSize(Self.size)
        window.center()

        super.init(window: window)
        window.delegate = self

        onEveryChange(self) { controller in
            if onboarding.step == nil { controller.close() }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("built in code, never from a nib") }

    func show() {
        NSApp.show(self)
    }
}

extension OnboardingWindow: NSWindowDelegate {
    /// Reported on the next run-loop turn, not inline, or this would be freed while AppKit is still
    /// inside the close.
    func windowWillClose(_ notification: Notification) {
        NSApp.returnToTheMenuBar(closing: window)
        DispatchQueue.main.async { [whenClosed, window] in
            window?.contentViewController = nil
            whenClosed()
        }
    }
}

/// The step onboarding is on, or nothing once it has ended.
struct ShownStep: View {
    let onboarding: Onboarding
    let chooseActions: (Int) -> Void

    var body: some View {
        switch onboarding.step {
        case .welcome: WelcomeStep(onboarding: onboarding)
        case .permission: PermissionStep(onboarding: onboarding)
        case .firstGesture: FirstGestureStep(onboarding: onboarding)
        case .finish: FinishStep(onboarding: onboarding, chooseActions: chooseActions)
        case .updates: UpdatesStep(onboarding: onboarding)
        case nil: EmptyView()
        }
    }
}
