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
        var next: PermissionAnswer
        var asks = 0
        init(_ next: PermissionAnswer) { self.next = next }
    }

    var asks: Int { state.asks }

    init(allowed: Bool, route: Permission.Route = .switchOn) {
        let state = State(allowed ? .allowed : .missing)
        self.state = state
        permission = Permission(
            answer: state.next, read: { state.next }, openThePane: {},
            askMacOS: { state.asks += 1 }, clock: HandWoundClock(), route: route)
    }

    func move(to allowed: Bool) async {
        state.next = allowed ? .allowed : .missing
        await permission.readAgain()
        await Task.yield()
    }
}
