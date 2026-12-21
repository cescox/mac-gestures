import AppKit
import CoreGraphics
import Foundation
import Recognition

/// The gesture events touches ride on; which one carries a given touch is undocumented. Not
/// `magnify`: AppKit cannot bridge it from a tap and logs every one, and its touches arrive on
/// `gesture` anyway.
private let gestureEventTypes: [NSEvent.EventType] = [
    .rotate, .beginGesture, .endGesture, .gesture, .swipe, .smartMagnify,
]

/// The only code that touches Apple's touch APIs: a listen-only tap over the gesture events and
/// the button, handing on each as one `TrackpadEvent`. A press `EventFilter` takes never reaches
/// it. Events the stream does not stamp are handed on with no instant.
@MainActor
final class TrackpadSensor {
    /// The tap while running; dropping it stops it.
    private var tap: EventTap?

    private let heard: (TrackpadEvent, Instant?) -> Void

    private var departures: TrackpadWatch?

    /// False once a start could not watch the registry: fingers on a trackpad that leaves then
    /// stay until listening stops.
    private(set) var watchesDepartures = true

    /// `heard` stays bound for the sensor's life, and is told of every press from any device.
    init(heard: @escaping (TrackpadEvent, Instant?) -> Void) {
        self.heard = heard
    }

    /// Creates the tap, listening until `stop`. False if it could not be, which a missing
    /// permission does not cause. True on a sensor already running.
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }

        // Unowned: the tap lives inside this object, and its callbacks stop with it.
        tap = EventTap(
            .listenOnly,
            over: EventTap.mask(of: gestureEventTypes) | EventTap.mask(of: PressPhase.downsAndUps),
            reenabled: { [unowned self] in tapReenabled() },
            drops: { [unowned self] event in
                handle(event)
                return false
            }
        )
        guard tap != nil else { return false }

        departures = TrackpadWatch(.departed) { [weak self] in self?.trackpadDisconnected() }
        watchesDepartures = departures != nil
        return true
    }

    /// Drops the tap and says listening stopped: a finger down now will never be reported lifting.
    func stop() {
        tap = nil
        departures = nil
        heard(.stopped, nil)
    }

    /// After macOS disabled the tap: a gap, in which a lift may have gone unreported.
    func tapReenabled() {
        heard(.gap, nil)
    }

    /// A trackpad left the registry, which one unknown. Drops no touch: macOS ends a remaining
    /// trackpad's touches as the other goes, and dropping them first would read as a tap.
    func trackpadDisconnected() {
        heard(.disconnected, nil)
    }

    /// Passes a press or release on, and reads the touches off any other event. Not private, for
    /// tests.
    func handle(_ event: CGEvent) {
        guard !event.isPostedByTheApp else { return }
        if let press = PressPhase(of: event) {
            if let told = press.told(of: event) { heard(told, Instant(event)) }
            return
        }
        guard let bridged = NSEvent(cgEvent: event) else { return }
        let reported = bridged.allTouches()
        guard !reported.isEmpty else { return }
        if !Self.keepsTrackpadsListed, let device = reported.first?.device as? NSObject {
            Self.keepTrackpadsListed(classOf: device)
            Self.keepsTrackpadsListed = true
        }

        let touches = reported.compactMap { touch in
            Touch(touch, on: Self.trackpad(of: touch.device as? NSObject))
        }

        // The event's own timestamp: a clock read here is when the callback ran.
        heard(.touches(touches), Instant(bridged.timestamp))
    }

    /// The stand-in for a touch that reports no device: dropped, it would read as a trackpad
    /// delivering nothing. `nonisolated(unsafe)` because it is only a key, with nothing to race on.
    private nonisolated(unsafe) static let unattributed = NSObject()

    /// The device, or the stand-in, compared by `isEqual:`: the stream may hand out a fresh
    /// object for the same device.
    static func trackpad(of device: NSObject?) -> NSObject {
        device ?? unattributed
    }

    /// The system's notice that a trackpad was removed, on which AppKit forgets it.
    static let trackpadRemoved = Notification.Name("com.apple.MultitouchSupport.HID.DeviceRemoved")

    /// Whether AppKit has been taken off `trackpadRemoved`, once per process.
    private static var keepsTrackpadsListed = false

    /// Stops AppKit forgetting a trackpad the system says was removed. Without it a wake can
    /// leave the app deaf: macOS can announce a trackpad added then removed under one id, and
    /// AppKit drops the live one for good. Done at the first touch, when AppKit has subscribed.
    static func keepTrackpadsListed(
        classOf device: NSObject, on notices: NotificationCenter = DistributedNotificationCenter.default()
    ) {
        // Only the removal: a trackpad that really leaves stays listed, and on its return
        // the notice that it was added finds it there.
        notices.removeObserver(type(of: device) as AnyObject, name: trackpadRemoved, object: nil)
    }
}
