import CoreGraphics

/// What macOS 27.3 shows over System Settings' pane while a person allows the app, each sheet a
/// window of its own.
enum SystemSettingsSheet {
    /// Override System Protections, Cancel and Choose Apps.
    case overrideChoice
    /// The warnings, each with its OK, above Allow.
    case warnings
    /// The apps chosen after Choose Apps, or listed by the ⓘ of an app granted that way.
    case chosenApps
    /// Touch ID or a password, or confirming a removal.
    case confirmation
    /// A sheet this app has not seen: never guessed at.
    case unknown

    /// The sheet among System Settings' `windows`, in any order, or nil with none over the widest.
    /// Told by its own size, never the window's, which the person can resize; sizes are the ones
    /// macOS 27.3 draws. Touch ID sits over the sheet it confirms, so the wider sheet wins.
    init?(among windows: [CGRect]) {
        let byWidth = windows.sorted { $0.width > $1.width }
        guard byWidth.count > 1 else { return nil }
        let sheet = byWidth[1]
        switch sheet.width {
        case 520...560: self = sheet.height < 400 ? .overrideChoice : .warnings
        case 440...480: self = .chosenApps
        case ..<330: self = .confirmation
        default: self = .unknown
        }
    }
}
