import SwiftUI
import enum Recognition.GestureEvent

extension View {
    /// Runs `action` with every gesture event the history hears from now on, oldest first, each
    /// once. The total before the change is the cursor: one read of the engine can conclude more
    /// than one event, so a view keyed on the newest event alone would miss the rest.
    func onGestureEvents(
        from history: GestureHistory, perform action: @escaping ([GestureEvent]) -> Void
    ) -> some View {
        onChange(of: history.total) { handled, _ in
            action(history.events(since: handled))
        }
    }
}
