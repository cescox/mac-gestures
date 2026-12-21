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

    /// A click the app posts in macOS's place is not the person's press: heard, it would click
    /// again.
    @Test(arguments: [CGEventType.leftMouseDown, .leftMouseUp])
    func aClickTheAppPostedIsNotHeard(_ type: CGEventType) throws {
        var heard: [TrackpadEvent] = []
        let sensor = TrackpadSensor { said, _ in heard.append(said) }
        let event = try #require(Self.event(type, .left))
        event.markPostedByTheApp()

        sensor.handle(event)

        #expect(heard.isEmpty)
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

    /// A trackpad the system says was removed stays in AppKit's list: the class is taken off the
    /// removal notice alone, and the notice of one added still reaches it.
    @Test func aTouchDevicesClassIsTakenOffTheRemovalNoticeAlone() {
        let notices = NotificationCenter()
        let added = Notification.Name("com.apple.MultitouchSupport.HID.DeviceAdded")
        Listing.heard = []
        notices.addObserver(
            Listing.self, selector: #selector(Listing.removed(_:)), name: TrackpadSensor.trackpadRemoved,
            object: nil)
        notices.addObserver(Listing.self, selector: #selector(Listing.added(_:)), name: added, object: nil)

        TrackpadSensor.keepTrackpadsListed(classOf: Listing(), on: notices)
        notices.post(name: TrackpadSensor.trackpadRemoved, object: nil)
        notices.post(name: added, object: nil)

        #expect(Listing.heard == ["added"])
    }
}

/// Its class, not any one device, hears the notices, as AppKit's does.
private final class Listing: NSObject {
    nonisolated(unsafe) static var heard: [String] = []
    @objc static func added(_ notice: Notification) { heard.append("added") }
    @objc static func removed(_ notice: Notification) { heard.append("removed") }
}
