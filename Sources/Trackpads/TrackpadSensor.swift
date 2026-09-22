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

/// The only code that touches Apple's touch APIs: a listen-only `EventTap` over the gesture events,
/// read with `allTouches()`. It decides nothing. Listen-only: `EventFilter`, the tap that alters
/// events, is kept beside this, so touches are read by a tap that can never drop one.
@MainActor
public final class TrackpadSensor {
    /// The tap while running; dropping it stops it.
    private var tap: EventTap?

    private let report: ([Reading], [Sample], Instant) -> Void
    private let notice: (Notice) -> Void

    private var sampling = Sampling()

    public var touchesDown: Int { sampling.touchesDown }

    private var departures: TrackpadWatch?

    /// Both closures stay bound for the sensor's life: a notice can come before any tap exists, and
    /// a rebinding `start` would owe an answer to a second caller. `report` carries the readings
    /// too, so a watcher sees the stream rather than only this file's reading of it.
    public init(
        report: @escaping ([Reading], [Sample], Instant) -> Void,
        notice: @escaping (Notice) -> Void = { _ in }
    ) {
        self.report = report
        self.notice = notice
    }

    /// Creates the tap, listening until `stop`. False if it could not be, which a missing
    /// permission does not cause. True on a sensor already running.
    @discardableResult
    public func start() -> Bool {
        guard tap == nil else { return true }

        var mask: CGEventMask = 0
        for type in gestureEventTypes { mask |= (1 as CGEventMask) << CGEventMask(type.rawValue) }

        // Unowned: the tap lives inside this object, and its callbacks stop with it.
        tap = EventTap(
            .listenOnly, over: mask,
            reenabled: { [unowned self] in tapReenabled() },
            drops: { [unowned self] event in
                handle(event)
                return false
            }
        )
        guard tap != nil else { return false }

        departures = TrackpadWatch(.departed) { [weak self] in self?.forgetTrackpads() }
        if departures == nil { notice(.departuresUnwatched) }
        return true
    }

    /// Drops the tap and forgets every number with it. `start` builds a fresh one. Nothing watches
    /// the registry while stopped, so a trackpad that left and returned meanwhile would come back
    /// under a number never dropped. Announced, as a departure is.
    public func stop() {
        tap = nil
        departures = nil
        forgetTrackpads()
    }

    /// After macOS disabled the tap: a gap, in which a lift may have gone unreported.
    func tapReenabled() {
        sampling.forgetTouches()
        notice(.tapReenabled)
    }

    /// A departure, and a stop: forgets everything and says so. Any departure clears them all: it
    /// cannot be tied to an `NSTouch.device`, and a trackpad in use re-announces itself, at the
    /// cost of one retapped tap. The touches go too: the departed trackpad's never report their
    /// lift.
    func forgetTrackpads() {
        sampling.forgetAll()
        notice(.trackpadsForgotten)
    }

    private func handle(_ event: CGEvent) {
        guard let bridged = NSEvent(cgEvent: event) else { return }
        let reported = bridged.allTouches()
        guard !reported.isEmpty else { return }

        let readings = reported.compactMap { touch -> Reading? in
            guard let identity = touch.identity as? NSObject else { return nil }
            return Reading(
                identity: identity,
                device: touch.device as? NSObject,
                position: Point(
                    x: Double(touch.normalizedPosition.x),
                    y: Double(touch.normalizedPosition.y)
                ),
                phase: touch.phase,
                size: Size(
                    pointsWide: Double(touch.deviceSize.width),
                    pointsHigh: Double(touch.deviceSize.height)
                )
            )
        }

        // The event's own timestamp: a clock read here is when the callback ran.
        let time = Instant(bridged.timestamp)
        report(readings, sampling.samples(from: readings, at: time), time)
    }
}
