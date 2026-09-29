import AppKit
import SwiftUI

/// What a picked action still needs before it can fire, on its own row under the Action row.
/// Width ceilings go on the control, never a frame around it: a `maxWidth` frame in an `HStack`
/// takes all its width. Every control starts empty and answers nothing until filled.
struct ActionParameter: View {
    let asks: Action.Kind
    let action: Action?

    /// Which input just picked this control, or nil for one come back to; it decides where the
    /// keyboard ends. The sheet's fact: an empty control may already have been picked.
    let pickedWith: Input?

    let chosen: @MainActor (Action?) -> Void

    /// SwiftUI's own control takes SwiftUI's focus.
    @FocusState private var appButtonHasFocus: Bool

    var body: some View {
        switch asks {
        case .keyCombination: recorder
        case .modifier: modifier
        case .openApp: app
        case .openURL: address
        case .runShortcut: runShortcut
        // Picking either is the whole answer, so no entry asks for them.
        case .mediaKey, .middleClick: EmptyView()
        }
    }

    // MARK: The five

    private var recorder: some View {
        KeyCombinationRecorder(combination: combination, pickedWith: pickedWith) { chosen(.keyCombination($0)) }
            .frame(width: RecordingField.width)
    }

    private var modifier: some View {
        Self.picker(listing: Self.modifierKeys, selection: chosenModifier?.rawValue, pickedWith: pickedWith) { id in
            if let key = Action.ModifierKey(rawValue: id) { chosen(.modifier(key)) }
        }
    }

    static var modifierKeys: [ActionPicker.Entry] {
        Action.ModifierKey.allCases.map { ActionPicker.Entry(id: $0.rawValue, name: $0.name, showing: .modifier($0)) }
    }

    /// A nil selection is an id no entry carries, which leaves the control on its prompt.
    fileprivate static func picker(
        listing entries: [ActionPicker.Entry], selection: String?, pickedWith: Input?,
        picked: @escaping @MainActor (String) -> Void
    ) -> ActionPicker {
        ActionPicker(
            groups: [ActionPicker.Group(header: nil, entries: entries)],
            selection: selection ?? "",
            picked: { picked($0.id) },
            prompt: choosing,
            pickedWith: pickedWith,
            maxWidth: maximum)
    }

    /// Deferred: the menu that picked the entry is still unwinding, and a modal panel started
    /// inside it cannot be dismissed.
    @ViewBuilder private var app: some View {
        Button(action: choose) {
            // `ActionLabel` cuts the name to fit, so no frame has to cap it.
            if let url = chosenApp {
                ActionLabel(action: .openApp(url))
            } else {
                Text(Self.choosing)
            }
        }
        .focused($appButtonHasFocus)
        .onAppear {
            guard let pickedWith else { return }
            DispatchQueue.main.async {
                choose()
                if pickedWith == .keyboard { appButtonHasFocus = true }
            }
        }
    }

    private var address: some View {
        AddressField(address: chosenAddress, pickedWith: pickedWith) { chosen($0.map(Action.openURL)) }
            .frame(width: Self.addressWidth)
    }

    private var runShortcut: some View {
        ShortcutsPicker(chosen: chosenShortcut, pickedWith: pickedWith) {
            chosen(.runShortcut(name: $0))
        }
    }

    // MARK: What is filled in already

    private var combination: KeyCombination? {
        if case let .keyCombination(combination) = action { combination } else { nil }
    }

    private var chosenModifier: Action.ModifierKey? {
        if case let .modifier(modifier) = action { modifier } else { nil }
    }

    private var chosenApp: URL? {
        if case let .openApp(url) = action { url } else { nil }
    }

    private var chosenShortcut: String? {
        if case let .runShortcut(name) = action { name } else { nil }
    }

    private var chosenAddress: String {
        if case let .openURL(url) = action { url.absoluteString } else { "" }
    }

    /// Nothing is stored but the path: launching an app from the sandbox needs no bookmark or
    /// entitlement.
    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        chosen(.openApp(url))
    }

    /// The room a row leaves beside its title; contents are named by the person.
    private static let maximum: CGFloat = 280

    /// A field has no width of its own.
    private static let addressWidth = maximum

    /// Also what VoiceOver names the control where it cannot take the row's title.
    static func title(asking kind: Action.Kind) -> String {
        switch kind {
        case .keyCombination:
            String(localized: "Keys", comment: "The keys an action presses: the heading over single-key actions such as Escape and Return in the action list, and the title of the row in a gesture's sheet holding the key combination recorder.")
        case .modifier:
            String(localized: "Key", comment: "Title of the row in a gesture's sheet holding the pop-up of modifier keys.")
        case .openApp:
            String(localized: "App", comment: "Title of the row in a gesture's sheet holding the button that chooses the application to open.")
        case .openURL:
            String(localized: "Address", comment: "Title of the row in a gesture's sheet holding the field for the web address to open.")
        case .runShortcut:
            String(localized: "Shortcut", comment: "Title of the row in a gesture's sheet holding the pop-up of the person's own Shortcuts, and what VoiceOver names that pop-up.")
        // Picking either is the whole answer, so no entry asks for them.
        case .mediaKey, .middleClick:
            ""
        }
    }

    static let choosing = String(
        localized: "Choose…",
        comment: """
            Shown on a control in a gesture's sheet that has nothing chosen in it yet: the Action \
            pop-up, the button that opens the panel for picking which application an action \
            launches, and the pop-ups listing modifier keys and the person's own Shortcuts.
            """)
}

extension ActionParameter {
    /// Where the library lacks the chosen Shortcut it shows as gone: warned and unpickable. Gone
    /// only once the library is known.
    static func shortcutEntries(library: [String]?, chosen: String?) -> [ActionPicker.Entry] {
        shortcuts(library: library, chosen: chosen).map { name in
            var entry = ActionPicker.Entry(id: name, name: name, keycap: nil)
            if let library, name == chosen, !library.contains(name) {
                entry.icon = .warning
                entry.isEnabled = false
            }
            return entry
        }
    }

    /// The library plus the chosen Shortcut where absent, so a deleted one still shows.
    static func shortcuts(library: [String]?, chosen: String?) -> [String] {
        let library = library ?? []
        guard let chosen, !library.contains(chosen) else { return library }
        return library + [chosen]
    }
}

/// Opens itself once the names are in: a menu popped before the read is empty. With none to
/// list it is a caption.
private struct ShortcutsPicker: View {
    @Environment(\.shortcuts) private var names
    let chosen: String?
    let pickedWith: Input?
    let picked: @MainActor (String) -> Void

    var body: some View {
        if let names, names.isEmpty {
            Text(Self.none).foregroundStyle(.secondary)
        } else {
            // Open only once the library is in.
            ActionParameter.picker(listing: ActionParameter.shortcutEntries(library: names, chosen: chosen),
                                   selection: chosen, pickedWith: names == nil ? nil : pickedWith, picked: picked)
                // The row's title, so VoiceOver names the pop-up as the row does.
                .accessibilityLabel(ActionParameter.title(asking: .runShortcut))
        }
    }

    private static let none = String(
        localized: "No Shortcuts",
        comment: "Dim words in place of the pop-up listing the person's own Shortcuts, in a gesture's sheet bound to a Shortcut when the Shortcuts app has none left to list.")
}
