import struct Recognition.Gesture

extension SystemGesture {
    /// An entry for a test that reads none of the pane's words: heading and choice are left blank.
    static func taking(
        _ takes: @escaping @Sendable (Gesture) -> Bool,
        key: String = "tap", onValue: Int = 2, name: String = "Look up"
    ) -> SystemGesture {
        SystemGesture(key: key, onValue: onValue, name: name, heading: "", choice: "", takes: takes)
    }
}
