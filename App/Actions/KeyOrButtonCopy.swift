import Foundation

extension KeyOrButton.ModifierKey {
    /// What the key is called wherever one is named. Read, not drawn as a symbol: ⌥ alone cannot
    /// say which of the two it is.
    var name: String {
        switch self {
        case .function:
            String(localized: "Fn", comment: "The Fn modifier key, offered as an action on its own.")
        case .leftControl:
            String(localized: "Left Control", comment: "The left-hand Control key, offered as an action on its own.")
        case .rightControl:
            String(localized: "Right Control", comment: "The right-hand Control key, offered as an action on its own.")
        case .leftOption:
            String(localized: "Left Option", comment: "The left-hand Option key, offered as an action on its own.")
        case .rightOption:
            String(localized: "Right Option", comment: "The right-hand Option key, offered as an action on its own.")
        case .leftShift:
            String(localized: "Left Shift", comment: "The left-hand Shift key, offered as an action on its own.")
        case .rightShift:
            String(localized: "Right Shift", comment: "The right-hand Shift key, offered as an action on its own.")
        case .leftCommand:
            String(localized: "Left Command", comment: "The left-hand Command key, offered as an action on its own.")
        case .rightCommand:
            String(localized: "Right Command", comment: "The right-hand Command key, offered as an action on its own.")
        }
    }
}

extension KeyOrButton.MediaKey {
    /// What the key is called wherever one is named. ⏯ is a glyph the volume and mute keys do not
    /// have.
    var name: String {
        switch self {
        case .playPause:
            String(localized: "Play / Pause", comment: "Action: the play-pause key.")
        case .nextTrack:
            String(localized: "Next Track", comment: "Action: the skip-forward key.")
        case .previousTrack:
            String(localized: "Previous Track", comment: "Action: the skip-back key.")
        case .volumeUp:
            String(localized: "Volume Up", comment: "Action: the volume-up key.")
        case .volumeDown:
            String(localized: "Volume Down", comment: "Action: the volume-down key.")
        case .mute:
            String(localized: "Mute", comment: "Action: the mute key.")
        }
    }
}
