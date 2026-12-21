import Foundation
import Testing

/// Accessibility Zoom's scroll gesture, read from the keys System Settings writes and kept current
/// by watching them.
@MainActor
@Suite struct ScrollZoomTests {
    /// The keys System Settings › Accessibility › Zoom writes, spelled here from the pane's
    /// behaviour so a wrong entry cannot agree with itself.
    private static let toggle = "closeViewScrollWheelToggle"
    private static let modifier = "closeViewScrollWheelModifiersInt"
    /// The pop-up's choices as stored: the event flag of each key.
    private static let option = 524_288
    private static let command = 1_048_576

    @Test func offUnwrittenZoomsWithNoKey() {
        let domains = Domains()
        defer { domains.remove() }

        #expect(domains.scrollZoom().modifiers == nil)
    }

    /// The pop-up starts on Control and writes nothing until it is moved.
    @Test func onWithTheModifierUnwrittenZoomsWithControl() {
        let domains = Domains()
        defer { domains.remove() }
        domains.universalAccess.defaults.set(true, forKey: Self.toggle)

        #expect(domains.scrollZoom().modifiers == .control)
    }

    @Test func theChosenModifierIsTheOneThatZooms() {
        let domains = Domains()
        defer { domains.remove() }
        domains.universalAccess.defaults.set(true, forKey: Self.toggle)
        domains.universalAccess.defaults.set(Self.command, forKey: Self.modifier)

        #expect(domains.scrollZoom().modifiers == .command)
    }

    @Test func turnedOnLaterIsSeen() async {
        let domains = Domains()
        defer { domains.remove() }
        let scrollZoom = domains.scrollZoom()

        domains.universalAccess.defaults.set(Self.option, forKey: Self.modifier)
        domains.universalAccess.defaults.set(true, forKey: Self.toggle)

        #expect(await eventually { scrollZoom.modifiers == .option })
    }

    @Test func turnedOffLaterIsSeen() async {
        let domains = Domains()
        defer { domains.remove() }
        domains.universalAccess.defaults.set(true, forKey: Self.toggle)
        let scrollZoom = domains.scrollZoom()

        domains.universalAccess.defaults.set(false, forKey: Self.toggle)

        #expect(await eventually { scrollZoom.modifiers == nil })
    }
}
