import Testing
import enum Recognition.Gesture

/// What `Assembly` wires between the app's objects: one moved, another seen to follow.
@MainActor
@Suite struct AssemblyTests {
    @Test func theSwitchInTheStoreReachesListening() {
        let app = AppParts(isOn: true)
        defer { app.remove() }

        app.settingsStore.settings.isOn = false
        #expect(!app.listening.isOn)

        app.settingsStore.settings.isOn = true
        #expect(app.listening.isOn)
    }

    @Test func theMultipleTapsSwitchInTheStoreReachesTheBindings() {
        let app = AppParts()
        defer { app.remove() }
        let double = Gesture.taps(fingers: 3, count: 2)
        app.boundActions[double] = .middleClick

        app.settingsStore.settings.thresholds.isMultiTapOn = false
        #expect(app.boundActions.status(of: double) == .hidden)

        app.settingsStore.settings.thresholds.isMultiTapOn = true
        #expect(app.boundActions.status(of: double) == .running(.middleClick))
    }

    @Test func aBoundSwipeReachesTheMonitor() async {
        let app = AppParts()
        defer { app.remove() }
        #expect(app.assembly.trackpadMonitor.claims.scrolls.isEmpty)

        app.boundActions[.swipe(fingers: 3, .left)] = .middleClick
        #expect(await eventually { app.assembly.trackpadMonitor.claims.scrolls == [3] })

        app.boundActions[.swipe(fingers: 3, .left)] = nil
        #expect(await eventually { app.assembly.trackpadMonitor.claims.scrolls.isEmpty })
    }

    @Test func aBoundClickReachesTheMonitor() async {
        let app = AppParts()
        defer { app.remove() }
        #expect(app.assembly.trackpadMonitor.claims.clicks.isEmpty)

        app.boundActions[.click(fingers: 4)] = .middleClick
        #expect(await eventually { app.assembly.trackpadMonitor.claims.clicks == [4] })
        #expect(app.assembly.trackpadMonitor.claims.scrolls.isEmpty)

        app.boundActions[.click(fingers: 4)] = nil
        #expect(await eventually { app.assembly.trackpadMonitor.claims.clicks.isEmpty })
    }

    @Test func aSwipeBoundAtTheLastLaunchReachesTheMonitorAtOnce() {
        let domains = Domains()
        domains.boundActions()[.swipe(fingers: 3, .left)] = .middleClick

        let app = AppParts(domains: domains)
        defer { app.remove() }

        #expect(app.assembly.trackpadMonitor.claims.scrolls == [3])
    }
}
