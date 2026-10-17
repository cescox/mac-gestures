// Scoped, because `SwiftUI` declares a `Gesture` of its own.
import struct Recognition.Gesture
import SwiftUI

extension View {
    /// Asks before a gesture's action is taken off, from a `RemoveActionButton`.
    func confirmingRemoval(of gesture: Gesture, isPresented: Binding<Bool>,
                           remove: @escaping () -> Void) -> some View {
        confirmationDialog(
            String(
                localized: "Remove the action from \(gesture.shortName)?",
                comment: "Heading of the confirmation before a gesture's action is taken off. The value is the gesture's name on its page, such as Swipe Up or 2 Taps."),
            isPresented: isPresented
        ) {
            Button(
                String(localized: "Remove", comment: "Confirms taking a gesture's action off."),
                role: .destructive, action: remove)
        } message: {
            Text(String(
                localized: "The gesture will do nothing until you choose another action.",
                comment: "Under the heading of the confirmation before a gesture's action is taken off."))
        }
    }
}
