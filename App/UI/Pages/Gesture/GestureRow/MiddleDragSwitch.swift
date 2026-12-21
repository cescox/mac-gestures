// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

/// Middle Drag's switch, in place of a move's row: on is the moving hand bound to the middle
/// button. While on, a ⚠︎ beside it says when Zoom's scroll gesture takes the drag with a key held.
struct MiddleDragSwitch: View {
    let gesture: Gesture
    /// Opens the row's sheet on Zoom's scroll gesture.
    let explainScrollZoom: (KeyCombination.Modifiers) -> Void

    @Environment(BoundActions.self) private var boundActions
    @Environment(ScrollZoom.self) private var scrollZoom

    var body: some View {
        let isOn = boundActions[gesture] != nil
        Toggle(isOn: Binding(
            get: { isOn },
            set: { boundActions[gesture] = $0 ? .middleClick : nil }
        )) {
            HStack {
                Text(gesture.shortName)
                Spacer()
                if isOn, let keys = scrollZoom.modifiers {
                    warning(keys)
                }
            }
        }
        .help(Self.help)
        .accessibilityLabel(gesture.shortName)
        .accessibilityHint(Self.help)
    }

    /// Its own button beside the switch, so a click on it never moves the switch.
    private func warning(_ keys: KeyCombination.Modifiers) -> some View {
        let title = SystemGestureCopy(scrollZoom: keys).title
        return Button { explainScrollZoom(keys) } label: {
            Image(systemName: "exclamationmark.triangle")
                .symbolRenderingMode(.multicolor)
                .font(GestureRow.glyph)
        }
        .buttonStyle(.borderless)
        .help(title)
        .accessibilityLabel(title)
    }

    private static let help = String(
        localized: "Drags like a mouse's middle button, for 3D and CAD apps.",
        comment: """
            Help tag of the Middle Drag switch on a gesture page, and what VoiceOver reads as its \
            hint: while on, moving that many fingers holds the middle mouse button down and moves \
            the pointer, which 3D and CAD apps such as Blender and FreeCAD pan and rotate with.
            """)
}
