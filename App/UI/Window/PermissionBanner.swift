import SwiftUI

/// The strip across the top of every page while macOS is not allowing the app to watch the
/// trackpad, and the button that goes where it is fixed.
/// Shown whatever the switch says. Tinted so it does not read as one more section of a grouped
/// form.
struct PermissionBanner: View {
    /// How much of the system yellow the ground takes.
    private static let tint = 0.15

    /// Half the system's own padding, which makes this a strip rather than a card.
    private static let vertical: CGFloat = 8

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.yellow)
                .font(.title3)
                // Decoration: the words carry the same news.
                .accessibilityHidden(true)
            Text(AccessibilityPermission.trouble)
            Spacer()
            Button(AccessibilityPermission.remedy) { AccessibilityPermission.allow() }
        }
        // Horizontal is the system's own, so words begin where padded content elsewhere does.
        .padding(.horizontal)
        .padding(.vertical, Self.vertical)
        // Stops at the titlebar: a background reaches into the safe area, which under a full-size
        // content view is the titlebar, and would tint the window's title.
        .background(Color.yellow.opacity(Self.tint), ignoresSafeAreaEdges: [])
    }
}
