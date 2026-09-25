import Foundation

/// Two things joined on one drawn line, with the catalog's separator, so every language joins them
/// the same way. `Announcement` is the same join for a screen reader.
enum Display {
    static func joined(_ first: String, _ second: String) -> String {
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
}
