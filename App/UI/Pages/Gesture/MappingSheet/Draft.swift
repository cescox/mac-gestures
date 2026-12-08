import Foundation

extension MappingSheet {
    /// What the sheet holds while somebody decides: the action Done would store, and the entry it
    /// was picked from where that entry still needs filling in.
    struct Draft: Equatable {
        private(set) var action: Action?

        private(set) var asking: Asking?

        /// Whether Remove Action emptied it, so Done takes the action off rather than waiting.
        private(set) var isRemoving = false

        init(saved: Action?) {
            action = saved
        }

        /// The entry the Action pop-up shows: the one that names the action, else the one being
        /// picked, else the one for its kind. A recording that spells a preset becomes that entry
        /// at once.
        @MainActor var shown: OfferedActions.Offer? {
            let stored = OfferedActions.offer(for: action)
            if let stored, stored.asks == nil { return stored }
            if let asking, let picked = OfferedActions.offer(id: asking.id) { return picked }
            return stored ?? emptied.flatMap(OfferedActions.offer(id:))
        }

        private var emptied: String?

        /// An entry that is the whole answer is the action; a different one needing filling clears
        /// what was there; the entry already in force keeps what it holds, so *Open App…* over
        /// *Firefox* asks for the panel back.
        @MainActor mutating func pick(_ offer: OfferedActions.Offer, with input: PointerOrKeyboard) {
            isRemoving = false
            if offer.id != shown?.id { action = offer.action }
            asking = Asking(picking: offer, with: input, after: asking)
        }

        mutating func remove() {
            self = Draft(saved: nil)
            isRemoving = true
        }

        @MainActor mutating func fill(_ answer: Action?) {
            if answer == nil { emptied = shown?.id }
            action = answer
        }

        /// The count makes one asking differ from the next: picking the entry in force must rebuild
        /// its control.
        struct Asking: Hashable {
            let id: String
            let input: PointerOrKeyboard
            let count: Int

            init?(picking offer: OfferedActions.Offer, with input: PointerOrKeyboard, after previous: Asking?) {
                guard offer.asks != nil else { return nil }
                id = offer.id
                self.input = input
                count = (previous?.count ?? 0) + 1
            }
        }
    }
}
