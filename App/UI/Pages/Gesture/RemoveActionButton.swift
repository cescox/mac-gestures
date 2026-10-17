import SwiftUI

/// The button that takes a gesture's action off, shared by the sheet and the row's menu.
///
/// It removes nothing itself: the caller raises `confirmingRemoval` from the row or sheet, since a
/// menu item's view is gone once the menu closes and a dialog from it would have nowhere to appear.
struct RemoveActionButton: View {
    /// Destructive in the sheet's buttons; nil in the row's menu, which marks nothing so.
    var role: ButtonRole?
    let action: () -> Void

    var body: some View {
        Button(
            String(
                localized: "Remove Action…",
                comment: "Button at the leading edge of a gesture's sheet, and item in a gesture row's secondary-click menu, that takes the gesture's action off. The ellipsis says a confirmation follows."),
            role: role, action: action)
    }
}
