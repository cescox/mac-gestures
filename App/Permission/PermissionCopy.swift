import Foundation

/// What a person is told about the permission, wherever it shows.
extension Permission {
    /// What is wrong, in a person's words: the banner and onboarding's heading, not the status
    /// menu.
    static var trouble: String {
        String(
            localized: "\(Bundle.main.name) can't see your trackpad",
            comment: """
                Shown while macOS is not allowing the app to watch the trackpad — as the banner \
                across the settings window, and as the heading of onboarding's permission step on \
                any launch but the first. True whether the app has never been allowed or was \
                allowed and then turned off, so it says nothing about what the app can still do. \
                %@ is the app's name.
                """
        )
    }

    /// The ask, as a heading: onboarding's permission step.
    static var title: String {
        String(
            localized: "Allow \(Bundle.main.name)",
            comment: """
                Heading of onboarding's permission step on the app's first launch. The paragraph \
                under it says what the permission is for. %@ is the app's name.
                """)
    }

    /// Names no pane, because the pane's name depends on the macOS.
    static var remedy: String {
        String(
            localized: "Allow Access…",
            comment: """
                The button in the banner beside that line, and the status-bar menu item under \
                "Not seeing your trackpad". Names no System Settings pane on purpose: its name \
                differs between macOS versions. The ellipsis is honest: pressing it opens System \
                Settings, and on some macOS versions the system's own dialog.
                """
        )
    }

    /// What the app never does with the permission, and where anyone can check: under onboarding's
    /// ask, beside a lock.
    static var promise: AttributedString {
        AttributedString(
            localized: """
                It never reads what you type, and nothing leaves your Mac. \
                [See the code](https://github.com/cescox/mac-gestures).
                """,
            comment: """
                Beside a lock, under the paragraph of onboarding's permission step: what the app \
                never does with the permission; "It" is the app, named just before. The brackets \
                make a link to the app's public source code, so anyone can check; translate the \
                words inside them and keep the address in parentheses unchanged.
                """)
    }
}
