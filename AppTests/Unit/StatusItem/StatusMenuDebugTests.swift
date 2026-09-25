import Foundation
import Recognition
import Testing

/// What the debug section's state line says, read as the values `lines` answers.
@MainActor
@Suite struct StatusMenuDebugTests {
    @Test func switchedOffSaysSo() {
        let app = AppParts(isOn: false)
        defer { app.remove() }

        #expect(StatusMenuDebug().lines(listening: app.listening, attached: []).state == "Off")
    }

    @Test func aTapThatIsNotRunningSaysItWouldNotStart() {
        let app = AppParts()
        defer { app.remove() }

        #expect(StatusMenuDebug().lines(listening: app.listening, attached: []).state
            == "The tap would not start")
    }

    @Test func listeningWithNothingArrivedSaysSo() {
        let app = AppParts()
        defer { app.remove() }
        app.listening.attempt()

        #expect(StatusMenuDebug().lines(listening: app.listening, attached: []).state
            == "No contacts yet")
    }

    @Test(arguments: [
        (1, "2 samples from 1 of 1 trackpad"),
        (2, "2 samples from 1 of 2 trackpads"),
    ])
    func contactsArrivedAreCountedAgainstTheTrackpadsAttached(attached: Int, line: String) throws {
        let app = AppParts()
        defer { app.remove() }
        app.listening.attempt()
        let debug = StatusMenuDebug()
        debug.record([Self.sample(touch: 1), Self.sample(touch: 2)])
        let trackpads = try (1...attached).map { number in
            try #require(Trackpad(properties: ["Multitouch ID": NSNumber(value: number)]))
        }

        #expect(debug.lines(listening: app.listening, attached: trackpads).state == line)
    }

    private static func sample(touch: Int) -> Sample {
        Sample(
            touch: Touch(value: touch), trackpad: TrackpadNumber(value: 1),
            position: Position(x: 10, y: 10), phase: .down,
            size: Size(millimetresWide: 156, high: 110))
    }
}
