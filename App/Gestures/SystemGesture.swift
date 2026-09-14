import struct Recognition.Gesture

/// One System Settings option that makes macOS act on a gesture itself while it is on. Which
/// gestures it takes is a rule, never a list. Only `onValue` means on: anything else reads as off,
/// so a setting macOS renames or moves leaves the app firing.
struct SystemGesture: Sendable {
    /// The key System Settings writes in the trackpad's preference domain when the option moves.
    /// The domain's own spelling, never the global mirror's, which answers a read the domain is
    /// silent on.
    let key: String
    let onValue: Int
    /// As System Settings spells it, so a note and the log say the words the pane shows.
    let name: String
    /// The heading it sits under in the Trackpad pane. A link reaches the pane and no deeper.
    let heading: String
    /// The choice under which the option is on, as the pane's pop-up spells it.
    let choice: String
    /// Which of the app's gestures macOS takes while the option is on.
    let takes: @Sendable (Gesture) -> Bool

    /// *Look up & data detectors* set to *Tap with Three Fingers*: every three-finger gesture is
    /// macOS's. macOS also moves this itself: switching *Force Click and haptic feedback* off
    /// re-picks it, so the setting is watched rather than checked when an action is bound.
    static let lookUp = SystemGesture(
        key: "TrackpadThreeFingerTapGesture",
        onValue: 2,
        name: String(
            localized: "Look up & data detectors",
            comment: """
                The macOS trackpad option that hands three-finger taps to Look up, named on the \
                Three Fingers page's note and in the log line for a tap left to it. Must match \
                System Settings › Trackpad › Point & Click in this language: the Trackpad \
                extension's string GNAME_LOOKUP.
                """),
        heading: String(
            localized: "Point & Click",
            comment: """
                The heading of the Trackpad pane that Look up & data detectors sits under, named \
                in the help tag of the button that opens the pane. Must match System Settings › \
                Trackpad in this language: the Trackpad extension's string Point & Click.
                """),
        choice: String(
            localized: "Tap with Three Fingers",
            comment: """
                The choice of Look up & data detectors under which macOS takes three-finger taps, \
                named in the help tag of the line saying so. Must match the pop-up in System \
                Settings › Trackpad › Point & Click in this language: the Trackpad extension's \
                string GNAME_LOOKUP_T3FAP.
                """),
        takes: { $0.fingers == 3 })

    static let all = [lookUp]
}

extension SystemGesture: Equatable {
    /// The same option is the same key at the same value; the name and the rule follow from that.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.key == rhs.key && lhs.onValue == rhs.onValue
    }
}
