/// From macOS 27.3, one thing to do in System Settings to give the app the permission, named by
/// macOS's own buttons; which one the person is at is read off macOS's answer and the sheet shown.
enum PermissionInstruction: Hashable {
    /// Taking the app off the list after Choose Apps, which limited it to chosen apps.
    case remove
    case add
    case override
    /// Getting through macOS's warnings, then Allow and Touch ID.
    case confirm

    /// The way to the permission, in order. Removing comes before it, unnumbered, and only after
    /// Choose Apps.
    static let numbered: [PermissionInstruction] = [.add, .override, .confirm]

    /// The one the person is at, or nil over a sheet the app has not seen. macOS writes the limited
    /// permission the moment Choose Apps is pressed, seconds before a read sees it, so the list of
    /// chosen apps already counts as that answer.
    init?(answer: PermissionAnswer, sheet: SystemSettingsSheet?) {
        switch answer {
        case .chosenAppsOnly:
            self = .remove
            return
        // Given, the panel goes before any instruction this tells is shown.
        case .allowed, .missing: break
        }
        switch sheet {
        case nil: self = .add
        case .overrideChoice: self = .override
        case .warnings, .confirmation: self = .confirm
        case .chosenApps: self = .remove
        case .unknown: return nil
        }
    }

    /// The instruction shown, from what each look at System Settings sees. It moves only to one
    /// seen on looks in a row, since one sheet giving way to the next leaves the pane bare for an
    /// instant, and back to adding only after more.
    struct Tracker {
        private(set) var instruction: PermissionInstruction?
        private var sheet: SystemSettingsSheet?
        private var candidate: PermissionInstruction?
        private var looks = 0

        init(answer: PermissionAnswer, sheet: SystemSettingsSheet?) {
            instruction = PermissionInstruction(answer: answer, sheet: sheet)
            candidate = instruction
            self.sheet = sheet
        }

        /// Whether macOS's answer must be read before `see`, being all that tells an instruction
        /// followed from one abandoned: as a sheet comes or goes, and on every look while a bare
        /// pane would take the panel back to adding: Choose Apps answers after its sheet goes.
        func needsRead(answer: PermissionAnswer, sheet: SystemSettingsSheet?) -> Bool {
            sheet != self.sheet
                || PermissionInstruction(answer: answer, sheet: sheet) == .add && instruction != .add
        }

        /// Whether the instruction `answer` and `sheet` tell is now the one shown.
        mutating func see(answer: PermissionAnswer, sheet: SystemSettingsSheet?) -> Bool {
            self.sheet = sheet
            let seen = PermissionInstruction(answer: answer, sheet: sheet)
            looks = seen == candidate ? looks + 1 : 1
            candidate = seen
            // Back to adding only after longer than macOS takes to write Choose Apps' answer once
            // its sheet has gone.
            guard seen != instruction, looks >= (seen == .add ? 4 : 2) else { return false }
            instruction = seen
            return true
        }
    }
}
