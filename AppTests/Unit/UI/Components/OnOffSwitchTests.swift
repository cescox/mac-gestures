import AppKit
import Testing

@MainActor
@Suite struct OnOffSwitchTests {
    @Test func theSwitchShowsWhatTheStoreHolds() async {
        let app = AppParts(isOn: true)
        defer { app.remove() }
        let control = OnOffSwitch(settingsStore: app.settingsStore)
        #expect(control.state == .on)

        app.settingsStore.settings.isOn = false

        #expect(await eventually { control.state == .off })
    }
}
