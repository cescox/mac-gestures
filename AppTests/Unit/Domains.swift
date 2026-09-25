import Foundation

/// Three fresh suites for the trackpad's domain, the Dock's and the app's, and the objects reading
/// them. Never the real domains: a write would change the machine running the test.
@MainActor
struct Domains {
    let trackpad = DefaultsSuite.fresh()
    let dock = DefaultsSuite.fresh()
    let app = DefaultsSuite.fresh()

    func gestures(entries: [SystemGesture] = SystemGesture.allCases) -> SystemGestures {
        SystemGestures(entries: entries, trackpad: trackpad.name, dock: dock.name)
    }

    /// Built twice, the second reads back what the first stored, as a relaunch does.
    func store(isMultiTapOn: Bool = true) -> BoundActions {
        BoundActions(
            defaults: app.defaults, systemGestures: gestures(), isMultiTapOn: isMultiTapOn)
    }

    func turnOn(_ option: SystemGesture) {
        trackpad.defaults.set(option.onValue, forKey: option.key)
        if let dockSwitch = option.dockSwitch {
            dock.defaults.set(true, forKey: dockSwitch.key)
        }
    }

    func remove() {
        trackpad.remove()
        dock.remove()
        app.remove()
    }
}
