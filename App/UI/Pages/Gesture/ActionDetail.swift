import AppKit
import SwiftUI

/// The second line of a row: what a picked action still needs before it can fire. It sits beside
/// the picker, so every row keeps one height. Every ceiling is on the thing inside the control,
/// never on a frame around it: a `maxWidth` frame pushes the control to one end of itself. A
/// control just picked makes itself ready; one that appears because the window opened waits.
struct ActionDetail: View {
    let asks: Action.Kind
    let action: Action?

    /// Which input somebody has just picked this control with, or nil for one they came back to. It
    /// decides where the keyboard ends up: a keyboard pick takes it and keeps it, a pointer pick
    /// leaves no focus behind, except the field, which takes it to be typed in either way.
    let pickedWith: Input?

    let chosen: @MainActor (Action) -> Void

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
        ActionPicker(
            groups: Self.list(Action.ModifierKey.allCases.map { ($0.rawValue, $0.name) }),
            selection: chosenModifier?.rawValue ?? "",
            picked: { pick in
                if let key = Action.ModifierKey(rawValue: pick.id) { chosen(.modifier(key)) }
            },
            prompt: Self.choosing,
            opensOnAppear: pickedWith != nil,
            takesFocusOnAppear: pickedWith == .keyboard,
            maxWidth: Self.maximum)
    }

    /// One unheaded group of plain entries. Nothing is selected until somebody selects it: the
    /// caller binds an id no entry carries, which leaves the control on its prompt.
    fileprivate static func list(_ entries: [(id: String, name: String)]) -> [ActionPicker.Group] {
        [ActionPicker.Group(header: nil, entries: entries.map {
            ActionPicker.Entry(id: $0.id, name: $0.name, combination: nil)
        })]
    }

    /// Deferred: the menu that picked the entry is still unwinding, and a modal panel started
    /// inside it cannot be dismissed.
    @ViewBuilder private var app: some View {
        let chosen = chosenApp.map { (url: $0, name: name(of: $0)) }
        Button(action: choose) {
            if let chosen {
                Label {
                    Text(chosen.name)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        // A ceiling has to cap, not fill: asking for the ideal width makes the
                        // frame report the name's own.
                        .frame(maxWidth: Self.nameWidth, alignment: .leading)
                        .fixedSize(horizontal: true, vertical: false)
                } icon: {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: chosen.url.path))
                        .resizable().frame(width: 16, height: 16)
                }
            } else {
                Text(Self.choosing)
            }
        }
        .accessibilityLabel(chosen?.name ?? Self.choosing)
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
        AddressField(address: chosenAddress, pickedWith: pickedWith) { chosen(.openURL($0)) }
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

    /// What the Finder calls it: an application's file name and displayed name differ when
    /// localised.
    private func name(of url: URL) -> String {
        FileManager.default.displayName(atPath: url.path)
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

    /// How wide any of these may get. The window is a fixed width and the row already carries a
    /// count and a picker, so the completing control is what gives.
    fileprivate static let maximum: CGFloat = 180

    /// Where a long application name stops: the ceiling, less the icon and the button's bezel.
    private static let nameWidth = maximum - 50

    /// A field has no width of its own.
    private static let addressWidth = maximum

    /// One word for every control that has appeared with nothing in it yet.
    fileprivate static let choosing = String(
        localized: "Choose…",
        comment: """
            Shown on a control that has appeared with nothing chosen in it yet: the button that \
            opens the panel for picking which application an action launches, and the pop-ups \
            listing modifier keys and the person's own Shortcuts.
            """)
}

/// The person's own Shortcuts, listed by name. It opens itself once the names are in: a menu popped
/// before the read answers is empty. With none to list it is a caption, not a control: a pop-up
/// over nothing to choose is a dead end.
private struct ShortcutsPicker: View {
    @Environment(\.shortcuts) private var names
    let chosen: String?
    let pickedWith: Input?
    let picked: @MainActor (String) -> Void

    var body: some View {
        if let names, names.isEmpty {
            Text(Self.none).foregroundStyle(.secondary)
        } else {
            ActionPicker(
                groups: ActionDetail.list((names ?? []).map { ($0, $0) }),
                selection: chosen ?? "",
                picked: { picked($0.id) },
                prompt: ActionDetail.choosing,
                opensOnAppear: pickedWith != nil && names != nil,
                takesFocusOnAppear: pickedWith == .keyboard,
                maxWidth: ActionDetail.maximum)
                .accessibilityLabel(String(
                    localized: "Shortcut",
                    comment: "VoiceOver, for the popup listing the person's own Shortcuts."))
        }
    }

    private static let none = String(
        localized: "No Shortcuts",
        comment: "Dim words in place of the pop-up listing the person's own Shortcuts, on a row bound to a Shortcut when the Shortcuts app has none left to list.")
}
