import AppKit
import SwiftUI

/// The ask for Accessibility at full size: what the app is, the one permission it cannot work
/// without, and the button.
/// A sheet, so it blocks what is behind it without disabling anything. Dismissing it hands the job
/// to the banner.
struct PermissionSheet: View {
    /// Told when the person puts this away themselves, so nothing raises it again this run.
    let dismiss: @MainActor () -> Void

    /// Wide enough that the paragraph breaks into a few lines rather than one long one.
    private static let width: CGFloat = 420

    /// What VoiceOver calls the sheet. Set on the sheet's own view by `Window`: a hosting
    /// controller's view is the element VoiceOver lands on.
    static let name = String(
        localized: "\(Bundle.main.name) needs one permission",
        comment: """
            Heading of the sheet the app puts over its settings window while macOS has not allowed \
            it to watch the trackpad. The paragraph under it says which permission and why. %@ is the app's name.
            """
    )

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "hand.tap.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
                // Decoration: the heading says what this is.
                .accessibilityHidden(true)
            Text(Self.name)
                .font(.title2)
                .fontWeight(.semibold)
            Text(
                """
                \(Bundle.main.name) turns deliberate taps on your trackpad into actions. macOS only lets an app \
                watch the trackpad once you allow Accessibility.
                """,
                comment: """
                    The paragraph on the sheet that asks for the permission. Accessibility is \
                    named exactly as System Settings names it, so it can be found there. Nothing \
                    here says what the app can still do without it: the app creates no tap at all \
                    until it is allowed. %@ is the app's name.
                    """
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

            // The way out beside the way on, which makes this a sheet rather than a wall; Not Now
            // is the plain button.
            HStack {
                Button(Self.notNow) { dismiss() }
                Button(AccessibilityPermission.remedy) { AccessibilityPermission.allow() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .padding(.top, 8)
        }
        .frame(width: Self.width)
        .padding()
    }

    private static var notNow: String {
        String(
            localized: "Not Now",
            comment: """
                Button that puts away a sheet offering the way to System Settings — the \
                permission ask, and the one saying which macOS setting has a gesture — without \
                changing anything. Named as macOS names it in its own prompts.
                """
        )
    }
}

extension PermissionSheet {
    /// The sheet while it is up, and the watch that takes it down.
    /// A type of its own because its life is not the window's: it ends when the denial clears or
    /// the person puts it away.
    @MainActor
    final class Raised {
        private let permission: AccessibilityPermission
        private let listening: Listening
        /// The window this is a sheet on. Weak: a window releases its properties in no stated
        /// order.
        private weak var over: NSWindow?
        /// The sheet itself, nil once it has gone, which stops it ending twice: the person's
        /// dismissal and the denial clearing can arrive in either order.
        private var sheet: NSWindow?
        /// Told when the sheet goes, so whoever raised it can let this go; dropping that reference
        /// ends the watch.
        private let whenEnded: @MainActor () -> Void

        /// Raises the sheet over `window`, or answers nil where there is nothing to ask for.
        /// Failable because the watch runs its body at once: a sheet built with nothing to ask
        /// would end itself inside its own `init`.
        init?(
            over window: NSWindow,
            permission: AccessibilityPermission,
            listening: Listening,
            whenEnded: @escaping @MainActor () -> Void
        ) {
            guard permission.isDenied(whileOn: listening) else { return nil }
            self.permission = permission
            self.listening = listening
            self.over = window
            self.whenEnded = whenEnded

            let host = NSHostingController(
                rootView: PermissionSheet(dismiss: { [weak self] in self?.end() }))
            // The sheet's own view: a hosting controller's view is the element VoiceOver lands on.
            host.view.setAccessibilityLabel(PermissionSheet.name)
            let sheet = NSWindow(contentViewController: host)
            self.sheet = sheet
            window.beginSheet(sheet)

            onEveryChange(self) { raised in
                guard raised.sheet != nil else { return }
                guard !raised.permission.isDenied(whileOn: raised.listening) else { return }
                raised.end()
            }
        }

        private func end() {
            guard let sheet else { return }
            self.sheet = nil
            over?.endSheet(sheet)
            whenEnded()
        }
    }
}
