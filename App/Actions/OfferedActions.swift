import CoreGraphics
import Foundation

/// Every action the picker lists, in order. A preset is a way of writing a key combination, not a
/// case of `Action`: picking *Copy* stores ⌘C, so the row claims only what is true. Computed,
/// because the keyboard can change while the app runs.
@MainActor
enum OfferedActions {
    struct Offer: Identifiable, Hashable {
        let id: String
        let name: String
        /// What picking it binds; nil where a detail control has to be filled in first.
        let action: Action?
        let detail: Detail?

        /// The keycap drawn beside the name; nil rather than empty, so the row leaves no gap.
        @MainActor
        var combination: String? {
            switch action {
            case let .keyCombination(combination): combination.spelled.isEmpty ? nil : combination.spelled
            case let .mediaKey(mediaKey): mediaKey.symbol
            default: nil
            }
        }
    }

    /// What a picked entry still needs before it can fire.
    enum Detail: Hashable {
        case keyCombination, modifier, app, url, shortcutName
    }

    /// Entries under one heading; nil where there is none. A missing entry is dropped, not offered
    /// inert.
    struct Group {
        let header: String?
        let offers: [Offer]

        init(header: String?, offers: [Offer?]) {
            self.header = header
            self.offers = offers.compactMap { $0 }
        }
    }

    /// What was built, and the keyboard it was built for. Rebuilt only when the keyboard changes:
    /// building costs a Text Input Services call per preset.
    private static var built: (keyboard: String, groups: [Group])?

    static var groups: [Group] {
        let keyboard = KeyboardLayout.inForce
        if let built, built.keyboard == keyboard { return built.groups }
        let groups = offered()
        built = (keyboard, groups)
        return groups
    }

    private static func offered() -> [Group] {
        [
            // First: these are what the app does. An empty row pops the list from its top.
            Group(header: nil, offers: [
                Offer(id: "keyCombination",
                      name: String(localized: "Key Combination…", comment: "Action: any key combination the person presses. The ellipsis says a recorder follows."),
                      action: nil, detail: .keyCombination),
                Offer(id: "modifierKey",
                      name: String(localized: "Modifier Key…", comment: "Action: a modifier key on its own, such as Right Option. The ellipsis says a choice follows."),
                      action: nil, detail: .modifier),
                Offer(id: "openApp",
                      name: String(localized: "Open App…", comment: "Action: launches an application. Named as the Shortcuts app names its own action. The ellipsis says a choice follows."),
                      action: nil, detail: .app),
                Offer(id: "openURL",
                      name: String(localized: "Open URL…", comment: "Action: opens a web address. Named as the Shortcuts app names its own action, singular because one address is opened. The ellipsis says a choice follows."),
                      action: nil, detail: .url),
                Offer(id: "runShortcut",
                      name: String(localized: "Run Shortcut…", comment: "Action: runs one of the person's own Shortcuts. Named as the Shortcuts app names its own action. The ellipsis says a choice follows."),
                      action: nil, detail: .shortcutName),
            ]),
            Group(header: String(localized: "Pointer", comment: "Heading over the mouse-button actions in the action picker."), offers: [
                Offer(id: "middleClick",
                      name: String(localized: "Middle Click", comment: "Action: the middle mouse button, which no trackpad has."),
                      action: .middleClick, detail: nil),
            ]),
            Group(header: String(localized: "Edit", comment: "Heading over the clipboard actions in the action picker."), offers: [
                combination("copy", name: String(localized: "Copy", comment: "Action: sends ⌘C."), "c", .command),
                combination("cut", name: String(localized: "Cut", comment: "Action: sends ⌘X."), "x", .command),
                combination("paste", name: String(localized: "Paste", comment: "Action: sends ⌘V."), "v", .command),
                combination("pasteAsText", name: String(localized: "Paste as Text", comment: "Action: sends ⌥⇧⌘V, which pastes without formatting."), "v", [.option, .shift, .command]),
                combination("undo", name: String(localized: "Undo", comment: "Action: sends ⌘Z."), "z", .command),
            ]),
            Group(header: String(localized: "Tabs", comment: "Heading over the tab actions in the action picker."), offers: [
                combination("closeTab", name: String(localized: "Close Tab", comment: "Action: sends ⌘W."), "w", .command),
                combination("newTab", name: String(localized: "New Tab", comment: "Action: sends ⌘T."), "t", .command),
                combination("reopenTab", name: String(localized: "Reopen Tab", comment: "Action: sends ⇧⌘T, which reopens the tab last closed."), "t", [.shift, .command]),
            ]),
            Group(header: String(localized: "Keys", comment: "Heading over the single-key actions in the action picker."), offers: [
                key("escape", name: String(localized: "Escape", comment: "Action: sends the Escape key."), 53),
                key("return", name: String(localized: "Return", comment: "Action: sends the Return key."), 36),
            ]),
            Group(header: String(localized: "Media", comment: "Heading over the playback actions in the action picker."), offers: [
                media(.playPause),
                media(.nextTrack),
                media(.previousTrack),
                media(.mute),
            ]),
            Group(header: String(localized: "Screen", comment: "Heading over the whole-screen actions in the action picker."), offers: [
                combination("screenshot", name: String(localized: "Screenshot", comment: "Action: sends ⇧⌘5, which opens the screenshot controls."), "5", [.shift, .command]),
                combination("fill", name: String(localized: "Fill", comment: "Action: sends fn⌃F, which fills the screen with the front window."), "f", [.function, .control]),
                combination("lockScreen", name: String(localized: "Lock Screen", comment: "Action: sends ⌃⌘Q, which locks the screen."), "q", [.control, .command]),
            ]),
        ]
    }

    static var all: [Offer] { groups.flatMap(\.offers) }

    /// Which line the picker shows for what is stored, or nil where nothing is. Every kind of
    /// `Action` must be reachable from the list: a nil for a firing action would make the row lie.
    static func offer(for action: Action?) -> Offer? {
        guard let action else { return nil }
        let offers = all
        if let named = offers.first(where: { $0.action == action }) { return named }

        let detail: Detail? = switch action {
        case .keyCombination: .keyCombination
        case .modifier: .modifier
        case .runShortcut: .shortcutName
        case .openApp: .app
        case .openURL: .url
        case .mediaKey, .middleClick: nil
        }
        guard let detail else { return nil }
        return offers.first { $0.detail == detail }
    }

    static func offer(id: String) -> Offer? {
        all.first { $0.id == id }
    }

    /// The action as its row shows it: the entry's name for a list entry, else what was chosen
    /// under the entry it was picked from.
    @MainActor
    static func name(of action: Action) -> String {
        if let offer = offer(for: action), offer.action == action { return offer.name }
        return switch action {
        case let .keyCombination(combination): combination.spelled
        case let .modifier(modifier): modifier.name
        case let .runShortcut(name): name
        case let .openApp(url): FileManager.default.displayName(atPath: url.path)
        case let .openURL(url): url.absoluteString
        // These are list entries outright, which `OfferedActionsTests` pins.
        case .mediaKey, .middleClick: offer(for: action)!.name
        }
    }

    // MARK: - Writing the list

    /// Dropped where the character has no key on this keyboard.
    private static func combination(
        _ id: String, name: String, _ character: String, _ modifiers: KeyCombination.Modifiers
    ) -> Offer? {
        KeyCombination(character, modifiers)
            .map { Offer(id: id, name: name, action: .keyCombination($0), detail: nil) }
    }

    private static func key(_ id: String, name: String, _ keycode: CGKeyCode) -> Offer {
        Offer(id: id, name: name, action: .keyCombination(KeyCombination(key: keycode)), detail: nil)
    }

    private static func media(_ mediaKey: Action.MediaKey) -> Offer {
        Offer(id: mediaKey.rawValue, name: mediaKey.name, action: .mediaKey(mediaKey), detail: nil)
    }
}

extension Action.MediaKey {
    /// The glyph on the key, where macOS draws one. Mute's key carries none.
    var symbol: String? {
        switch self {
        case .playPause: "⏯"
        case .nextTrack: "⏭"
        case .previousTrack: "⏮"
        case .mute: nil
        }
    }
}
