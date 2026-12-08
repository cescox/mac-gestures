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

    /// Read again as the sheet opens, since somebody comes back here after making one.
    @State private var shortcuts: [String]?

    private let saved: Action?

    /// `picking` opens the sheet with an entry already picked, as onboarding's own pop-up hands
    /// over one that asks for more.
    init(gesture: Gesture, saved: Action?, picking: OfferedActions.Offer? = nil) {
        self.gesture = gesture
        self.saved = saved
        var draft = Draft(saved: saved)
        if let picking { draft.pick(picking, with: .pointer) }
        _draft = State(initialValue: draft)
    }

    var body: some View {
        GestureSheetLayout(gesture: gesture) {
            Form {
                Section {
                    LabeledContent(Action.title) {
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
            // Part of the draft, so Cancel undoes it and nothing needs to ask first.
            if saved != nil && !draft.isRemoving {
                Button(Self.removeAction, role: .destructive) { draft.remove() }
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
        .readingShortcuts(into: $shortcuts)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(gesture.shortName)
    }

    /// Greyed while the draft holds an app or Shortcut that is gone, which Remove is for.
    static func canFinish(_ draft: Draft, shortcuts: [String]?) -> Bool {
        guard let action = draft.action else { return draft.isRemoving }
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

    /// Not `private`, so each action's sentence can be pinned in a test.
    static func caption(_ draft: Draft, shortcuts: [String]? = nil) -> String {
        guard let action = draft.action else {
            if draft.isRemoving {
                return String(localized: "Done removes the action from this gesture.", comment: "Under the form in a gesture's sheet after Remove Action was pressed: nothing is removed until Done, and Cancel keeps the action.")
            }
            switch draft.shown?.asks {
            case .keyCombination?:
                return String(localized: "Press the keys this gesture should send.", comment: "Under the form in a gesture's sheet, after Key Combination is picked and before any keys are recorded.")
            case .modifier?:
                return String(localized: "Choose the key to press on its own.", comment: "Under the form in a gesture's sheet, after Modifier Key is picked and before a key is chosen.")
            case .openApp?:
                return String(localized: "Choose the app to open.", comment: "Under the form in a gesture's sheet, after Open App is picked and before an application is chosen.")
            case .openURL?:
                return String(localized: "Type the URL to open.", comment: "Under the form in a gesture's sheet, after Open URL is picked and before a URL is typed.")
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
        return action.caption
    }

    private static let removeAction = String(
        localized: "Remove Action",
        comment: "Button at the leading edge of a gesture's sheet that empties it of its action; Done then takes the action off, and Cancel keeps it. No ellipsis: nothing follows.")

    private static let cancel = String(
        localized: "Cancel",
        comment: "Closes a gesture's sheet without changing what the gesture does.")
}
