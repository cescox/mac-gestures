// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// The sheet a gesture row opens to choose what the gesture does. It edits a draft and stores
/// nothing until Done, which stays greyed until the draft is whole.
struct MappingSheet: View {
    let gesture: Gesture

    @Environment(BoundActions.self) private var boundActions
    @Environment(\.dismiss) private var dismiss

    @State private var draft: Draft
    @State private var isConfirmingRemoval = false

    /// Read again as the sheet opens, since somebody comes back here after making one.
    @State private var shortcuts: [String]?

    private let saved: Action?

    init(gesture: Gesture, saved: Action?) {
        self.gesture = gesture
        self.saved = saved
        _draft = State(initialValue: Draft(saved: saved))
    }

    var body: some View {
        GestureSheetLayout(gesture: gesture) {
            Form {
                Section {
                    LabeledContent(Self.actionTitle) {
                        ActionPicker(
                            groups: Self.groups(shortcuts: shortcuts),
                            selection: draft.shown?.id ?? "",
                            picked: pick,
                            prompt: ActionParameter.choosing)
                    }
                    if let asks = draft.shown?.asks {
                        LabeledContent(ActionParameter.title(asking: asks)) {
                            ActionParameter(asks: asks, action: draft.action, pickedWith: draft.asking?.input) {
                                draft.fill($0)
                            }
                            // A new asking is a new control, so an entry picked again asks again.
                            .id(draft.asking)
                        }
                    }
                } footer: {
                    Text(Self.caption(draft, shortcuts: shortcuts))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .fitted()
            .environment(\.shortcuts, shortcuts)
        } buttons: {
            if saved != nil {
                RemoveActionButton(role: .destructive) { isConfirmingRemoval = true }
            }
            Spacer()
            Button(Self.cancel, role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            DoneButton {
                boundActions[gesture] = draft.action
                dismiss()
            }
            .disabled(!Self.canFinish(draft, shortcuts: shortcuts))
        }
        .confirmingRemoval(of: gesture, isPresented: $isConfirmingRemoval) {
            boundActions[gesture] = nil
            dismiss()
        }
        .readingShortcuts(into: $shortcuts)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(gesture.shortName)
    }

    /// Greyed while the draft holds an app or Shortcut that is gone, which Remove is for.
    static func canFinish(_ draft: Draft, shortcuts: [String]?) -> Bool {
        guard let action = draft.action else { return false }
        return !action.isMissing(shortcuts: shortcuts)
    }

    private func pick(_ pick: ActionPicker.Pick) {
        guard let offer = OfferedActions.offer(id: pick.id) else { return }
        draft.pick(offer, with: pick.input)
    }

    /// *Run Shortcut…* is greyed only once it is known there are none: greying during the read
    /// would flash.
    static func groups(shortcuts: [String]?) -> [ActionPicker.Group] {
        let noShortcuts = shortcuts?.isEmpty == true
        return OfferedActions.groups.map { group in
            ActionPicker.Group(title: group.title, entries: group.offers.map { offer in
                var entry = offer.action.map { ActionPicker.Entry(id: offer.id, name: offer.name, showing: $0) }
                    ?? ActionPicker.Entry(id: offer.id, name: offer.name, keycap: nil)
                if let asks = offer.asks {
                    entry.icon = ActionIcon(of: asks)
                    entry.asks = true
                }
                entry.isEnabled = !(offer.asks == .runShortcut && noShortcuts)
                return entry
            })
        }
    }

    // MARK: - Copy

    private static let actionTitle = String(
        localized: "Action",
        comment: "Title of the row in a gesture's sheet holding the pop-up that chooses what the gesture does.")

    /// Not `private`, so each action's sentence can be pinned in a test.
    static func caption(_ draft: Draft, shortcuts: [String]? = nil) -> String {
        guard let action = draft.action else {
            switch draft.shown?.asks {
            case .keyCombination?:
                return String(localized: "Press the keys this gesture should press.", comment: "Under the form in a gesture's sheet, after Key Combination is picked and before any keys are recorded.")
            case .modifier?:
                return String(localized: "Choose the key to press on its own.", comment: "Under the form in a gesture's sheet, after Modifier Key is picked and before a key is chosen.")
            case .openApp?:
                return String(localized: "Choose the app to open.", comment: "Under the form in a gesture's sheet, after Open App is picked and before an application is chosen.")
            case .openURL?:
                return String(localized: "Type the web address to open.", comment: "Under the form in a gesture's sheet, after Open URL is picked and before an address is typed.")
            case .runShortcut?:
                return String(localized: "Choose one of your shortcuts.", comment: "Under the form in a gesture's sheet, after Run Shortcut is picked and before a Shortcut is chosen.")
            case .mediaKey?, .middleClick?, nil:
                return String(localized: "Choose what happens when you make this gesture.", comment: "Under the form in a gesture's sheet while nothing is chosen.")
            }
        }
        if action.isMissing(shortcuts: shortcuts) {
            switch action {
            case .launch(.app):
                return String(localized: "This app is no longer on this Mac. Choose another, or remove the action.", comment: "Under the form in a gesture's sheet bound to an application that is no longer where it was when it was chosen.")
            case .launch(.shortcut):
                return String(localized: "This shortcut is no longer in your Shortcuts library. Choose another, or remove the action.", comment: "Under the form in a gesture's sheet bound to one of the person's own Shortcuts that has since been deleted or renamed.")
            case .press, .launch(.webAddress):
                break
            }
        }
        switch action {
        case let .press(.keyCombination(combination)):
            if draft.shown?.asks == nil {
                return String(localized: "Presses \(combination.symbols).", comment: "Under the form in a gesture's sheet bound to a preset such as Copy. The value is the preset's key combination as symbols, such as ⌘C.")
            }
            return String(localized: "Presses these keys. To change them, click the keys and press new ones.", comment: "Under the form in a gesture's sheet bound to a key combination the person recorded.")
        case let .press(.modifier(key)):
            return String(localized: "Presses \(key.name) on its own, then lets go.", comment: "Under the form in a gesture's sheet bound to a modifier key alone. The value is the key's name, such as Right Option.")
        case let .press(.mediaKey(key)):
            return String(localized: "Presses the \(key.name) key.", comment: "Under the form in a gesture's sheet bound to a media key. The value is the key's name, such as Play / Pause.")
        case .press(.middleButton):
            return String(localized: "Clicks the middle mouse button where the pointer is.", comment: "Under the form in a gesture's sheet bound to Middle Click.")
        case .launch(.app):
            return String(localized: "Opens the app, or brings it to the front if it’s already open.", comment: "Under the form in a gesture's sheet bound to opening an application.")
        case .launch(.webAddress):
            return String(localized: "Opens the address in your default browser.", comment: "Under the form in a gesture's sheet bound to opening a web address.")
        case .launch(.shortcut):
            return String(localized: "Runs the shortcut from your Shortcuts library.", comment: "Under the form in a gesture's sheet bound to one of the person's own Shortcuts.")
        }
    }

    private static let cancel = String(
        localized: "Cancel",
        comment: "Closes a gesture's sheet without changing what the gesture does.")
}
