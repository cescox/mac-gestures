import Carbon.HIToolbox
import CoreGraphics
import Foundation

/// Every action the picker lists, in order. A preset is a way of writing a key combination, not a
/// case of `Action`, so a row's name is read back from the combination stored. Computed, because
/// the keyboard can change while the app runs.
@MainActor
enum OfferedActions {
    struct Offer: Identifiable, Hashable {
        let id: String
        let name: String
        let picking: Picking

        enum Picking: Hashable {
            case binds(Action)
            case asks(Action.Kind)
        }

        var action: Action? {
            switch picking {
            case let .binds(action): action
            case .asks: nil
            }
        }

        var asks: Action.Kind? {
            switch picking {
            case .binds: nil
            case let .asks(kind): kind
            }
        }
    }

    /// Entries under one heading; nil where there is none. A missing entry is dropped, not offered
    /// inert.
    struct Group {
        let title: String?
        let offers: [Offer]

        init(title: String?, offers: [Offer?]) {
            self.title = title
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
            Group(title: nil, offers: [
                asking(.keyCombination, name: String(localized: "Key Combination…", comment: "Action: any key combination the person presses. The ellipsis says a recorder follows.")),
                asking(.modifier, name: String(localized: "Modifier Key…", comment: "Action: a modifier key on its own, such as Right Option. The ellipsis says a choice follows.")),
                asking(.openApp, name: String(localized: "Open App…", comment: "Action: launches an application. Named as the Shortcuts app names its own action. The ellipsis says a choice follows.")),
                asking(.openURL, name: String(localized: "Open URL…", comment: "Action: opens a web address. Named as the Shortcuts app names its own action, singular because one address is opened. The ellipsis says a choice follows.")),
                asking(.runShortcut, name: String(localized: "Run Shortcut…", comment: "Action: runs one of the person's own Shortcuts. Named as the Shortcuts app names its own action. The ellipsis says a choice follows.")),
            ]),
            Group(title: String(localized: "Pointer", comment: "Heading over the mouse-button actions in the action picker."), offers: [
                Offer(id: "middleClick",
                      name: Action.middleClick.name,
                      picking: .binds(.middleClick)),
            ]),
            Group(title: String(localized: "Edit", comment: "Heading over the clipboard actions in the action picker."), offers: [
                combination("copy", name: String(localized: "Copy", comment: "Action: sends ⌘C."), "c", .command),
                combination("cut", name: String(localized: "Cut", comment: "Action: sends ⌘X."), "x", .command),
                combination("paste", name: String(localized: "Paste", comment: "Action: sends ⌘V."), "v", .command),
                combination("pasteAsText", name: String(localized: "Paste as Text", comment: "Action: sends ⌥⇧⌘V, which pastes without formatting."), "v", [.option, .shift, .command]),
                combination("undo", name: String(localized: "Undo", comment: "Action: sends ⌘Z."), "z", .command),
            ]),
            Group(title: String(localized: "Tabs", comment: "Heading over the tab actions in the action picker."), offers: [
                combination("closeTab", name: String(localized: "Close Tab", comment: "Action: sends ⌘W."), "w", .command),
                combination("newTab", name: String(localized: "New Tab", comment: "Action: sends ⌘T."), "t", .command),
                combination("reopenTab", name: String(localized: "Reopen Tab", comment: "Action: sends ⇧⌘T, which reopens the tab last closed."), "t", [.shift, .command]),
            ]),
            Group(title: KeyCombination.title, offers: [
                key("escape", name: String(localized: "Escape", comment: "Action: sends the Escape key."), CGKeyCode(kVK_Escape)),
                key("return", name: String(localized: "Return", comment: "Action: sends the Return key."), CGKeyCode(kVK_Return)),
            ]),
            Group(title: String(localized: "Media", comment: "Heading over the playback actions in the action picker."), offers: [
                media(.playPause),
                media(.nextTrack),
                media(.previousTrack),
                media(.volumeUp),
                media(.volumeDown),
                media(.mute),
            ]),
            Group(title: String(localized: "Screen", comment: "Heading over the whole-screen actions in the action picker."), offers: [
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
        return offer(binding: action) ?? all.first { $0.asks == action.kind }
    }

    static func offer(binding action: Action) -> Offer? {
        all.first { $0.action == action }
    }

    static func offer(id: String) -> Offer? {
        all.first { $0.id == id }
    }


    private static func asking(_ kind: Action.Kind, name: String) -> Offer {
        Offer(id: kind.rawValue, name: name, picking: .asks(kind))
    }

    /// Dropped where the character has no key on this keyboard.
    private static func combination(
        _ id: String, name: String, _ character: String, _ modifiers: KeyCombination.Modifiers
    ) -> Offer? {
        KeyCombination(character, modifiers)
            .map { Offer(id: id, name: name, picking: .binds(.press(.keyCombination($0)))) }
    }

    private static func key(_ id: String, name: String, _ keycode: CGKeyCode) -> Offer {
        Offer(id: id, name: name, picking: .binds(.press(.keyCombination(KeyCombination(key: keycode)))))
    }

    private static func media(_ mediaKey: KeyOrButton.MediaKey) -> Offer {
        Offer(id: mediaKey.rawValue, name: mediaKey.name, picking: .binds(.press(.mediaKey(mediaKey))))
    }
}
