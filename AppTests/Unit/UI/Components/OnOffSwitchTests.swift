import AppKit
import Testing

@MainActor
@Suite struct OnOffSwitchTests {
    @Test func theSwitchFollowsTheStoreThroughListening() async {
        let app = AppParts(isOn: true)
        defer { app.remove() }
        let control = OnOffSwitch(listening: app.listening, settingsStore: app.settingsStore)
        #expect(control.state == .on)

        app.settingsStore.settings.isOn = false

        #expect(await eventually { control.state == .off })
        #expect(!app.listening.isOn)
    }
}
