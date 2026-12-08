import SwiftUI

/// The strip across the top of every page while the app is doing nothing: why, and for a missing
/// permission the button that asks for it; the switch just above turns the app back on. Shown from
/// `Listening.state`, so a missing permission outranks the switch. Tinted so it does not read as
/// one more section of a grouped form. Nothing to dismiss: the strip leaves with the state.
struct StatusBanner: View {
    enum Kind {
        /// Something to fix, in macOS's warning yellow.
        case permissionMissing
        /// A choice the person made, so neutral: it says why nothing works.
        case switchedOff

        init?(_ state: Listening.State) {
            switch state {
            case .permissionMissing: self = .permissionMissing
            case .switchedOff: self = .switchedOff
            case .watching, .notStarted: return nil
            }
        }
    }

    let kind: Kind

    /// Half the system's own padding, which makes this a strip rather than a card.
    private static let vertical: CGFloat = 8

    /// How much of the symbol's colour the strip takes behind the words.
    private static let tint = 0.15

    @Environment(Permission.self) private var permission

    var body: some View {
        HStack {
            // Hidden from VoiceOver: the words carry the news.
            Image(systemName: symbol)
                .foregroundStyle(colour)
                .accessibilityHidden(true)
                .font(.title3)
            Text(line)
            Spacer()
            if kind == .permissionMissing {
                Button(Permission.remedy) { permission.ask() }
            }
        }
        // Horizontal is the system's own, so words begin where padded content elsewhere does.
        .padding(.horizontal)
        .padding(.vertical, Self.vertical)
        // Stops at the titlebar: a background reaches into the safe area, which under a full-size
        // content view is the titlebar, and would tint the window's title.
        .background(colour.opacity(Self.tint), ignoresSafeAreaEdges: [])
    }

    // The app draws macOS's warning only for what cannot work.
    private var symbol: String {
        switch kind {
        case .permissionMissing: "exclamationmark.triangle.fill"
        case .switchedOff: "power"
        }
    }

    private var colour: Color {
        switch kind {
        case .permissionMissing: .yellow
        case .switchedOff: .secondary
        }
    }

    private var line: String {
        switch kind {
        case .permissionMissing: Permission.trouble
        case .switchedOff: Self.switchedOffLine
        }
    }

    private static var switchedOffLine: String {
        String(
            localized: "\(Bundle.main.name) is off. No action runs until you turn it on.",
            comment: """
                Across the top of every page of the settings window while the person has switched \
                the app off, just below the switch that turns it back on. %@ is the app's name.
                """)
    }
}
