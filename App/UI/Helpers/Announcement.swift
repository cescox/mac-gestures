import Foundation

/// Two things joined for a screen reader, with the comma the catalog's, so every announcement joins
/// them the same way in every language. `Display` is the same join, drawn.
enum Announcement {
    static func joined(_ first: String, _ second: String) -> String {
        String(
            localized: "\(first), \(second)",
            comment: """
                Two things joined by a comma, as VoiceOver reads them — "Three Fingers, 2 Taps" \
                for the pad demonstrating a gesture, "Three Fingers, 3 actions set" for a sidebar \
                row, "%@, Not seeing your trackpad" for the menu bar icon while something is \
                wrong. Both values arrive already built, so only the comma is yours. Never drawn \
                on screen.
                """
        )
    }
}
