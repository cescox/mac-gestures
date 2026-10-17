import Foundation

/// The join between two values on one line, with the separator the string catalog's so every pair
/// reads the same in every language: `drawn` for the screen, `spoken` for a screen reader.
enum Separator {
    /// Two things joined on one drawn line — "3 Fingers · 2 Taps".
    static func drawn(_ first: String, _ second: String) -> String {
        String(
            localized: "\(first) · \(second)",
            comment: """
                Two things joined on one line — "3 Fingers · 2 Taps" or "3 Fingers · Swipe Left" \
                for a gesture on Tuning's readout and along the bottom of onboarding's pad, \
                "Bluetooth · 158 × 98 mm" for how a trackpad is attached and how big it is on \
                General. Both values arrive already worded, so only the separator is yours.
                """
        )
    }

    /// Two things joined for a screen reader — "Three Fingers, 2 Taps".
    static func spoken(_ first: String, _ second: String) -> String {
        String(
            localized: "\(first), \(second)",
            comment: """
                Two things joined by a comma, as VoiceOver reads them — "Three Fingers, 2 Taps" \
                for the pad demonstrating a gesture or one that fired along the bottom of \
                onboarding's pad, "Three Fingers, Actions set" for a sidebar row, "%@, Not seeing \
                your trackpad" for the menu bar icon while something is wrong, "Copy, ⌘C" for an \
                action and its key combination. Both values arrive already built, so only the \
                comma is yours. Never drawn on screen.
                """
        )
    }

    /// Something and what it led to, on one drawn line — "3 Fingers · 1 Tap → Middle Click".
    static func drawn(_ cause: String, then effect: String) -> String {
        String(
            localized: "\(cause) → \(effect)",
            comment: """
                The line along the bottom of onboarding's pad after a gesture fires, as "3 Fingers \
                · 1 Tap → Middle Click". The first value is the gesture; the second is the action \
                the app ran, or the macOS setting that took the gesture instead. Both arrive \
                already worded, so only the arrow is yours.
                """
        )
    }

    /// The same line as `drawn(_:then:)`, said rather than drawn.
    static func spoken(_ cause: String, then effect: String) -> String {
        String(
            localized: "\(cause), then \(effect)",
            comment: """
                What VoiceOver reads for the line along the bottom of onboarding's pad after a \
                gesture fires, as "Three Fingers, 1 Tap, then Middle Click" — the line drawn as \
                "3 Fingers · 1 Tap → Middle Click". The first value is the gesture; the second is \
                the action the app ran, or the macOS setting that took the gesture instead. Both \
                arrive already built, so only the joining words are yours. Never drawn on screen.
                """
        )
    }
}
