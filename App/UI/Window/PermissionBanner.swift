import SwiftUI

/// The strip across the top of every page while macOS is not allowing the app to watch the
/// trackpad: what is wrong, and the button that goes where it is fixed. Shown whatever the switch
/// says, as `Listening.state` reports the permission ahead of it. Tinted so it does not read as
/// one more section of a grouped form, with the symbol and words carrying the same news. Nothing
/// to dismiss: the strip leaves when the permission is granted.
struct PermissionBanner: View {
    /// Half the system's own padding, which makes this a strip rather than a card.
    private static let vertical: CGFloat = 8

    /// How much of the symbol's yellow the strip takes behind the words.
    private static let tint = 0.15

    @Environment(AccessibilityPermission.self) private var permission

    var body: some View {
        HStack {
            // The app draws macOS's warning only for what cannot work. Hidden from VoiceOver: the
            // words carry the news.
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .accessibilityHidden(true)
                .font(.title3)
            Text(AccessibilityPermission.trouble)
            Spacer()
            Button(AccessibilityPermission.remedy) { permission.request() }
        }
        // Horizontal is the system's own, so words begin where padded content elsewhere does.
        .padding(.horizontal)
        .padding(.vertical, Self.vertical)
        // Stops at the titlebar: a background reaches into the safe area, which under a full-size
        // content view is the titlebar, and would tint the window's title.
        .background(Color.yellow.opacity(Self.tint), ignoresSafeAreaEdges: [])
    }
}
