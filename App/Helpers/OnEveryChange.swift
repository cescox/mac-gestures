import Foundation

/// Runs `body` now, and again every time anything it read has changed, for as long as `owner` is
/// alive. `withObservationTracking` reports one change and forgets, so this re-arms it, on the next
/// turn because the report arrives before the value has moved.
///
/// The owner is handed in, never reached for: the change handler is held by every object the body
/// read, so a handler holding the window would keep it alive for the life of the process, and
/// `[weak self]` inside the handler's `Task` does not prevent that. Not named `observe`: a member
/// of that name on `NSObject` wins over a free function.
@MainActor
func onEveryChange<Owner: AnyObject & Sendable>(
    _ owner: Owner, _ body: @escaping @MainActor (Owner) -> Void
) {
    withObservationTracking {
        body(owner)
    } onChange: { [weak owner] in
        Task { @MainActor in
            guard let owner else { return }
            onEveryChange(owner, body)
        }
    }
}
