import SwiftUI

/// General's row for the version that is running: when the app last looked for a newer one, and a
/// way to look now. An app that no update can replace says how to fix that instead.
struct VersionRow: View {
    @Environment(Updates.self) private var updates

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.title)
                // Once a minute, so "2 minutes ago" does not stand still while the page is open.
                TimelineView(.everyMinute) { context in
                    Text(
                        Self.caption(
                            lastCheck: updates.lastCheck, needsMoving: updates.needsMoving,
                            now: context.date))
                }
                .font(.callout)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Button(Self.checkNow) { updates.check() }
                .disabled(!updates.canCheck)
        }
    }

    static func caption(lastCheck: Date?, needsMoving: Bool, now: Date) -> String {
        if needsMoving {
            return String(
                localized: "Move \(Bundle.main.name) to the Applications folder",
                comment: """
                    On General, under the app's version, while it runs from where it was downloaded \
                    or from a disk image, where no update can replace it. %@ is the app's name.
                    """)
        }
        guard let lastCheck else {
            return String(
                localized: "Not checked yet",
                comment: "On General, under the app's version, before it has ever looked for a newer one.")
        }
        if now.timeIntervalSince(lastCheck) < 60 {
            return String(
                localized: "Last checked just now",
                comment: "On General, under the app's version, for a minute after it looked for a newer one.")
        }
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        let when = formatter.localizedString(for: lastCheck, relativeTo: now)
        return String(
            localized: "Last checked \(when)",
            comment: """
                On General, under the app's version: when it last looked for a newer one. %@ is how \
                long ago, as macOS words it: "2 minutes ago", "yesterday".
                """)
    }

    private static var title: String {
        String(
            localized: "Version \(Bundle.main.version)",
            comment: "On General, in Updates: the version of the app that is running. %@ is the version, such as 0.4.")
    }

    private static let checkNow = String(
        localized: "Check Now",
        comment: """
            Button on General's version row: looks for a newer version now and shows what it finds, \
            including that the app is up to date.
            """)
}
