import Foundation

/// How a tap count reads to a person: "1 Tap", "2 Taps". The plural comes from the catalog, never a
/// `count == 1` test. This cannot move into a package target: only Xcode compiles a String Catalog,
/// and a package would return the key with the number substituted, "1 Taps".
enum Taps {
    static func label(_ count: Int) -> String {
        String(localized: "\(count) Taps")
    }
}
