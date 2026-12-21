import Foundation

/// Fresh suites for the trackpad's domain, the Dock's, Accessibility's and the app's, and the
/// objects reading them. Never the real domains: a write would change the machine running the test.
@MainActor
struct Domains {
    let trackpad = DefaultsSuite.fresh()
    let dock = DefaultsSuite.fresh()
    let universalAccess = DefaultsSuite.fresh()
    let app = DefaultsSuite.fresh()

    func options(entries: [SystemOption] = SystemOption.allCases) -> SystemOptions {
        SystemOptions(entries: entries, trackpad: trackpad.name, dock: dock.name)
    }

    func scrollZoom() -> ScrollZoom {
        ScrollZoom(domain: universalAccess.name)
    }

    /// Built twice, the second reads back what the first stored, as a relaunch does.
    func boundActions(
        isMultiTapOn: @escaping @MainActor () -> Bool = { true }
    ) -> BoundActions {
        BoundActions(defaults: app.defaults, systemOptions: options(), isMultiTapOn: isMultiTapOn)
    }

    func turnOn(_ option: SystemOption) {
        switch option.onValue {
        case let .number(number): trackpad.defaults.set(number, forKey: option.key)
        case let .bool(isOn): trackpad.defaults.set(isOn, forKey: option.key)
        }
        if let dockSwitch = option.dockSwitch {
            dock.defaults.set(true, forKey: dockSwitch.key)
        }
    }

    func remove() {
        trackpad.remove()
        dock.remove()
        universalAccess.remove()
        app.remove()
    }
}
