import Foundation

/// How a gesture's counts read to a person: "3 Fingers", "2 Taps". Plurals come from the catalog,
/// never a `count == 1` test: several languages have more than two forms. Neither can move into a
/// package target: only Xcode compiles a String Catalog, and a package would return the key with
/// the number substituted, "1 Taps".
enum Fingers {
    /// Not the sidebar's spelling: `Page` has an entry per offered count, but the recogniser
    /// reports every count it sees.
    static func label(_ count: Int) -> String {
        String(
            localized: "\(count) Fingers",
            comment: """
                How many fingers a gesture is made of, on Tap Tuning's readout — as "3 Fingers" in \
                "3 Fingers · 2 Taps". Every count the trackpad reports reaches this, one included.
                """
        )
    }
}

enum Taps {
    /// One spelling for two places, so the sidebar and the demonstration's rows cannot drift apart.
    static func label(_ count: Int) -> String {
        String(
            localized: "\(count) Taps",
            comment: """
                How many taps a gesture is made of. Beside the action it fires in the sidebar, and \
                alone as a row on a gesture page.
                """
        )
    }
}
