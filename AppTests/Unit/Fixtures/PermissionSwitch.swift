import Clocks

/// The permission, as a switch in System Settings a test can move: `move(to:)` moves it and makes
/// the ask that hears it. Each move gets a turn of the main actor before the next, or two moves
/// would reach an `onEveryChange` watcher as none.
@MainActor
final class PermissionSwitch {
    let permission: AccessibilityPermission
    private let state: State

    /// A box, because the permission's closures are made before `self` is whole.
    private final class State {
        var next: Bool
        var requests = 0
        init(_ next: Bool) { self.next = next }
    }

    var requests: Int { state.requests }

    init(allowed: Bool) {
        let state = State(allowed)
        self.state = state
        permission = AccessibilityPermission(
            isAllowed: allowed, ask: { state.next }, openThePane: {},
            requestAccess: { state.requests += 1 }, clock: HandWoundClock())
    }

    func move(to allowed: Bool) async {
        state.next = allowed
        await permission.askAgain()
        await Task.yield()
    }
}
