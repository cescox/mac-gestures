import SwiftUI

/// Onboarding's ask for the permission: why macOS asks for so much, what the app never does, where
/// to go in System Settings, and the button that opens it. Nothing confirms the grant: onboarding
/// moves on by itself.
struct PermissionStep: View {
    let onboarding: Onboarding

    @Environment(Permission.self) private var permission

    var body: some View {
        StepLayout(
            onboarding: onboarding,
            // The ask while onboarding is owed; on a later launch, the banner's own line.
            title: onboarding.isOwed ? Permission.title : permission.trouble,
            // After Choose Apps, why the app asks to be removed before anything else.
            message: permission.answer == .chosenAppsOnly ? Self.chosenAppsMessage : Self.message
        ) {
            switch permission.route {
            case .switchOn: SystemSettingsRow(isOn: permission.isAllowed)
            // Where the way goes wrong: macOS's default limits the app to chosen apps, after which
            // removing it is what comes first.
            case .addAndOverride:
                SystemSettingsCloseUp(of: permission.answer == .chosenAppsOnly ? .remove : .override)
                    .frame(width: 460)
            }
        } content: {
            VStack(alignment: .leading, spacing: 12) {
                Assurance()
                switch permission.route {
                case .switchOn:
                    if permission.isWaiting {
                        Text(Self.waitingLine).foregroundStyle(.secondary)
                    } else {
                        Text(Self.dialogLine).foregroundStyle(.secondary)
                    }
                case .addAndOverride:
                    // The same before and after System Settings opens, so it stays.
                    PermissionInstructions(listed: Self.listed(after: permission.answer))
                }
            }
        } buttons: {
            Button(Self.notNow) { onboarding.next() }
            Button(Self.openSystemSettings) { onboarding.askForPermission() }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
        }
    }

    private static let message = String(
        localized: """
            \(Bundle.main.name) needs your permission to see your trackpad in every app and do \
            what you ask of it.
            """,
        comment: """
            The paragraph under the heading of onboarding's permission step: what the permission \
            is for, in the person's terms, before macOS shows its request and warnings. No \
            comparison with other apps: that is said beside the warnings, in the panel. Names no \
            System Settings pane, whose name differs between macOS versions. %@ is the app's name.
            """)

    private static let chosenAppsMessage = String(
        localized: """
            Choose Apps stops every action from working, even in the apps you chose. Remove \
            \(Bundle.main.name), then add it again.
            """,
        comment: """
            The paragraph under the heading of onboarding's permission step once the person chose \
            Choose Apps in System Settings: macOS then drops everything the app sends, so nothing \
            works, and the only way to every app is to remove the app and add it again. The step \
            to remove it follows. "Choose Apps" is macOS's button: use the words your macOS shows. \
            %@ is the app's name.
            """)

    /// The way to the permission, or after Choose Apps the one thing that comes first: macOS's
    /// list then holds the app already, so + offers it no more. The warnings are the panel's.
    static func listed(after answer: PermissionAnswer) -> [PermissionInstruction] {
        answer == .chosenAppsOnly ? [.remove] : [.add, .override]
    }

    /// macOS's dialog makes Deny its default button, so Return refuses.
    private static let dialogLine = AttributedString(
        localized: "If macOS asks, choose **Open\u{00A0}System\u{00A0}Settings**, not Deny.",
        comment: """
            Under the paragraph of onboarding's permission step, before System Settings is opened. \
            "Open System Settings" and "Deny" are the buttons of macOS's own dialog, whose default \
            is Deny: use the words your macOS shows. The asterisks set the button's name in bold; \
            its words are joined by non-breaking spaces so it never breaks; keep them.
            """)

    private static let waitingLine = String(
        localized: "Waiting for you to switch on \(Bundle.main.name)…",
        comment: """
            Replaces the line about macOS's dialog once System Settings has been opened from \
            onboarding, until the app is allowed. The app then comes back to the front by itself. \
            %@ is the app's name.
            """)

    private static let notNow = String(
        localized: "Not Now",
        comment: """
            Button on onboarding's permission step that moves on without the permission. The \
            menu bar icon goes on offering it.
            """)

    private static let openSystemSettings = String(
        localized: "Open System Settings",
        comment: """
            Default button on onboarding's permission step: opens System Settings at the pane \
            where the app is allowed, and on some macOS versions macOS then shows its own dialog \
            asking for the permission. No ellipsis, as macOS's own dialog names the same button.
            """)
}

/// The one thing to find in System Settings: the app's row, its switch turning on under a pointer.
/// Nothing of the pane around it, which every macOS draws and names differently.
private struct SystemSettingsRow: View {
    let isOn: Bool

    @State private var isDemonstratingOn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 5) {
                Image(systemName: "gearshape.fill").foregroundStyle(.secondary)
                Text(Self.systemSettings).foregroundStyle(.secondary)
                Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.tertiary)
                Text(Self.privacyAndSecurity).fontWeight(.medium)
            }
            .font(.system(size: 12))
            .padding(.leading, 4)
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 26, height: 26)
                Text(Bundle.main.name).font(.system(size: 14, weight: .medium))
                Spacer()
                DrawnSwitch(isOn: isOn || isDemonstratingOn)
                    .overlay(alignment: .bottomTrailing) {
                        if !isOn {
                            Image(systemName: "cursorarrow")
                                .font(.system(size: 18))
                                .shadow(color: .black.opacity(0.25), radius: 1)
                                .offset(x: 8, y: 14)
                        }
                    }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(width: 300)
            .background(.background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.separator)
            }
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
        }
        // A picture: VoiceOver hears the paragraph and the buttons, which say all of it.
        .accessibilityHidden(true)
        .task(id: isOn) {
            guard !isOn else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.2))
                withAnimation(.snappy) { isDemonstratingOn = true }
                try? await Task.sleep(for: .seconds(1.6))
                withAnimation(.snappy) { isDemonstratingOn = false }
            }
        }
    }

    private static let systemSettings = String(
        localized: "System Settings",
        comment: """
            In onboarding's picture of where to find the app: the name of macOS's System Settings \
            app, as your macOS names it.
            """)

    private static let privacyAndSecurity = String(
        localized: "Privacy & Security",
        comment: """
            In onboarding's picture of where to find the app, after "System Settings": the name \
            of its Privacy & Security section, as your macOS names it.
            """)
}

/// A switch drawn, never a control: the picture must not look clickable or take focus.
private struct DrawnSwitch: View {
    let isOn: Bool

    var body: some View {
        Capsule()
            .fill(isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary))
            .frame(width: 34, height: 20)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(.white)
                    .frame(width: 17, height: 17)
                    .padding(1.5)
                    .shadow(color: .black.opacity(0.2), radius: 0.5, y: 0.5)
            }
    }
}
