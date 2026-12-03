import Clocks

/// The permission, as a switch in System Settings a test can move: `move(to:)` moves it and makes
/// the read that hears it. Each move gets a turn of the main actor before the next, or two moves
/// would reach an `onEveryChange` watcher as none.
@MainActor
final class PermissionSwitch {
    let permission: Permission
    private let state: State

    /// A box, because the permission's closures are made before `self` is whole.
    private final class State {
        var next: Bool
        var asks = 0
        init(_ next: Bool) { self.next = next }
    }

    var asks: Int { state.asks }

    init(allowed: Bool) {
        let state = State(allowed)
        self.state = state
        permission = Permission(
            isAllowed: allowed, read: { state.next }, openThePane: {},
            askMacOS: { state.asks += 1 }, clock: HandWoundClock())
    }

    func move(to allowed: Bool) async {
        state.next = allowed
        await permission.readAgain()
        await Task.yield()
    }
}
