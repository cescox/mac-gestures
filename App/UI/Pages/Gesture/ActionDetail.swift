import AppKit
import SwiftUI

/// The second line of a row: what a picked action still needs before it can fire. It sits beside
/// the picker, so every row keeps one height. Every ceiling is on the thing inside the control,
/// never on a frame around it: a `maxWidth` frame pushes the control to one end of itself. An empty
/// control makes itself ready; one arriving full waits to be asked.
struct ActionDetail: View {
    let detail: OfferedActions.Detail
    let action: Action?

    /// Whether somebody has just asked for this control, rather than come back to an answer. The
    /// row's fact, not one this view can work out: an empty control may already have been asked.
    let asked: Bool

    let chosen: @MainActor (Action) -> Void

    var body: some View {
        switch detail {
        case .shortcut: recorder
        case .modifier: modifier
        case .app: app
        case .url: address
        case .shortcutName: shortcut
        }
    }

    // MARK: The five

    private var recorder: some View {
        ShortcutRecorder(combination: combination, armsOnAppear: asked) { chosen(.shortcut($0)) }
            .frame(width: Self.recorderWidth, height: 22)
    }

    private var modifier: some View {
        ActionPicker(
            groups: Self.list(Action.ModifierKey.allCases.map { ($0.rawValue, $0.name) }),
            selection: Binding(get: { chosenModifier?.rawValue ?? "" }) { id in
                if let key = Action.ModifierKey(rawValue: id) { chosen(.modifier(key)) }
            },
            prompt: Self.choosing,
            opensOnAppear: asked,
            maxWidth: Self.maximum)
    }

    /// One unheaded group of plain entries. Nothing is selected until somebody selects it: the
    /// caller binds an id no entry carries, which leaves the control on its prompt.
    static func list(_ entries: [(id: String, name: String)]) -> [ActionPicker.Group] {
        [ActionPicker.Group(header: nil, entries: entries.map {
            ActionPicker.Entry(id: $0.id, name: $0.name, combination: nil)
        })]
    }

    /// The panel opens itself, deferred rather than run where it is noticed: the menu that picked
    /// the entry is still unwinding, and a modal panel started inside that cannot be dismissed.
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
        .onAppear {
            guard asked else { return }
            DispatchQueue.main.async { choose() }
        }
    }

    private var address: some View {
        AddressField(address: chosenAddress, takesFocus: asked) { chosen(.openURL($0)) }
            .frame(width: Self.addressWidth)
    }

    private var shortcut: some View {
        ShortcutsPicker(chosen: chosenShortcut, opensOnAppear: asked) { chosen(.runShortcut(name: $0)) }
    }

    // MARK: What is filled in already

    private var combination: KeyCombination? {
        if case let .shortcut(combination) = action { combination } else { nil }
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
    static let maximum: CGFloat = 180

    /// Where a long application name stops: the ceiling, less the icon and the button's bezel.
    private static let nameWidth = maximum - 50

    /// A field and a recorder have no width of their own, so both are given one rather than
    /// collapsing.
    private static let addressWidth = maximum
    private static let recorderWidth: CGFloat = 120

    /// One word for every control that has appeared with nothing in it yet.
    static let choosing = String(
        localized: "Choose…",
        comment: """
            Shown on a control that has appeared with nothing chosen in it yet: the button that \
            opens the panel for picking which application an action launches, and the pop-ups \
            listing modifier keys and the person's own Shortcuts.
            """)
}

/// The person's own Shortcuts, listed by name. Read by a child `shortcuts` process, once when the
/// control appears, since it spawns a process. It opens itself once the names are in: a menu popped
/// before the process answers is empty.
private struct ShortcutsPicker: View {
    let chosen: String?
    let opensOnAppear: Bool
    let picked: @MainActor (String) -> Void

    @State private var names: [String] = []
    @State private var listed = false

    var body: some View {
        ActionPicker(
            groups: ActionDetail.list(names.map { ($0, $0) }),
            selection: Binding(get: { chosen ?? "" }) { picked($0) },
            prompt: ActionDetail.choosing,
            opensOnAppear: opensOnAppear && listed,
            maxWidth: ActionDetail.maximum)
            .accessibilityLabel(String(
                localized: "Shortcut",
                comment: "VoiceOver, for the popup listing the person's own Shortcuts."))
            .task {
                names = await Task.detached { Posting.shortcutNames() }.value
                listed = true
            }
    }
}

/// The field a URL action's address is typed into. What was typed is held here, not read back from
/// the store: an address binds only once it parses, so reading it back would erase keystrokes. It
/// binds on every keystroke that parses. An empty one takes the keyboard as it appears.
private struct AddressField: View {
    let address: String
    let takesFocus: Bool
    let typed: @MainActor (URL) -> Void

    @State private var text = ""
    @FocusState private var typing: Bool

    var body: some View {
        // Not localised: it is a URL, so a translator could only copy it back.
        TextField(text: $text, prompt: Text(verbatim: "https://…")) { EmptyView() }
            .labelsHidden()
            .accessibilityLabel(String(
                localized: "Web address",
                comment: "VoiceOver, for the field a URL action's address is typed into."))
            .focused($typing)
            .onAppear { text = address }
            // After the field is placed: focus asked for in `onAppear` lands on a view the window
            // lacks.
            .task { typing = takesFocus }
            .onChange(of: text) { _, entered in
                guard let url = URL(string: entered), url.scheme != nil else { return }
                typed(url)
            }
    }
}
