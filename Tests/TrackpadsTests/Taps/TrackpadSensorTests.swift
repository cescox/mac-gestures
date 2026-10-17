import AppKit
import Foundation
import Testing

import Recognition

@testable import Trackpads

/// What the sensor hands on, asked with no tap opened. What the engine makes of each is pinned in
/// its own tests.
@Suite @MainActor struct TrackpadSensorTests {
    /// The stream does not stamp it, so whoever holds both clocks places it.
    @Test func aTrackpadDisconnectedIsHeardUnstamped() {
        var heard: [(TrackpadEvent, Instant?)] = []
        let sensor = TrackpadSensor { heard.append(($0, $1)) }

        sensor.trackpadDisconnected()

        #expect(heard.map(\.0) == [.disconnected])
        #expect(heard.map(\.1) == [nil])
    }

    /// So the engine drops the touches a lift may have gone unreported for.
    @Test func theTapReenabledIsHeardAsAGap() {
        var heard: [TrackpadEvent] = []
        let sensor = TrackpadSensor { said, _ in heard.append(said) }

        sensor.tapReenabled()

        #expect(heard == [.gap])
    }

    /// Unannounced, every caller of `stop` would owe a second rule beside the call.
    @Test func stoppingIsHeard() {
        var heard: [TrackpadEvent] = []
        let sensor = TrackpadSensor { said, _ in heard.append(said) }

        sensor.stop()

        #expect(heard == [.stopped])
    }

    /// A two-finger click is the right button, and a press of any count is the engine's to judge.
    @Test(arguments: [(CGEventType.leftMouseDown, CGMouseButton.left), (.rightMouseDown, .right)])
    func aButtonGoingDownIsHeardAsAPress(_ type: CGEventType, _ button: CGMouseButton) throws {
        var heard: [TrackpadEvent] = []
        let sensor = TrackpadSensor { said, _ in heard.append(said) }

        sensor.handle(try #require(Self.event(type, button)))

        guard case let .pressed(press)? = heard.first, heard.count == 1 else {
            Issue.record("heard \(heard), not one press")
            return
        }
        #expect(press.button == Int(button.rawValue))
    }

    /// A press the filter takes, and its release, never reach this tap.
    @Test(arguments: [(CGEventType.leftMouseUp, CGMouseButton.left), (.rightMouseUp, .right)])
    func aButtonComingUpIsHeardAsARelease(_ type: CGEventType, _ button: CGMouseButton) throws {
        var heard: [TrackpadEvent] = []
        let sensor = TrackpadSensor { said, _ in heard.append(said) }

        sensor.handle(try #require(Self.event(type, button)))

        #expect(heard == [.released])
    }

    /// Discarded, they would read downstream as a trackpad that delivers nothing.
    @Test func touchesReportingNoDeviceShareOneTrackpadOfTheirOwn() {
        let none = TrackpadSensor.trackpad(of: nil)

        #expect(none == TrackpadSensor.trackpad(of: nil))
        #expect(none != TrackpadSensor.trackpad(of: NSNumber(value: 1)))
    }

    private static func event(_ type: CGEventType, _ button: CGMouseButton) -> CGEvent? {
        CGEvent(
            mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: button)
    }
}
