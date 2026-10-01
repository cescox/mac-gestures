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

/// The only code that touches Apple's touch APIs: a listen-only `EventTap` over the gesture events
/// and the button going down, so every press is heard, bound or not. It decides nothing.
/// Listen-only: `EventFilter`, the tap that alters events, is beside this, so touches are read by
/// a tap that can never drop one.
@MainActor
final class TrackpadSensor {
    /// The tap while running; dropping it stops it.
    private var tap: EventTap?

    private let stream: ([Reading], [Sample], Instant) -> Void
    private let pressed: (Press) -> Void
    private let notice: (Notice) -> Void

    private var sampling = Sampling()

    private var departures: TrackpadWatch?

    /// Both closures stay bound for the sensor's life: a notice can come before any tap exists, and
    /// a rebinding `start` would owe an answer to a second caller. `pressed` is told of every press
    /// this tap hears, from any finger count and device: which hand made it is the engine's to say.
    init(
        stream: @escaping ([Reading], [Sample], Instant) -> Void,
        pressed: @escaping (Press) -> Void = { _ in },
        notice: @escaping (Notice) -> Void = { _ in }
    ) {
        self.stream = stream
        self.pressed = pressed
        self.notice = notice
    }

    /// Creates the tap, listening until `stop`. False if it could not be, which a missing
    /// permission does not cause. True on a sensor already running.
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }

        // Unowned: the tap lives inside this object, and its callbacks stop with it.
        tap = EventTap(
            .listenOnly, over: EventTap.mask(of: gestureEventTypes + [.leftMouseDown]),
            reenabled: { [unowned self] in tapReenabled() },
            drops: { [unowned self] event in
                handle(event)
                return false
            }
        )
        guard tap != nil else { return false }

        departures = TrackpadWatch(.departed) { [weak self] in self?.trackpadLeft() }
        if departures == nil { notice(.departuresUnwatched) }
        return true
    }

    /// Forgotten because no report will name these numbers again: a finger down at the stop could
    /// never be reported lifting. Announced because whatever the app keys on them is now about
    /// nothing.
    func stop() {
        tap = nil
        departures = nil
        sampling.forgetAll()
        notice(.trackpadsForgotten)
    }

    /// After macOS disabled the tap: a gap, in which a lift may have gone unreported.
    func tapReenabled() {
        sampling.forgetTouches()
        notice(.tapReenabled)
    }

    /// A trackpad left the registry, which one unknown. Drops no touch: macOS ends a remaining
    /// trackpad's touches as the other goes, and dropping them first would read as a tap.
    func trackpadLeft() {
        notice(.trackpadLeft)
    }

    private func handle(_ event: CGEvent) {
        if event.type == .leftMouseDown {
            pressed(Press(event))
            return
        }
        guard let bridged = NSEvent(cgEvent: event) else { return }
        let reported = bridged.allTouches()
        guard !reported.isEmpty else { return }

        let readings = reported.compactMap { touch -> Reading? in
            guard let identity = touch.identity as? NSObject else { return nil }
            return Reading(
                identity: Identity(identity),
                trackpad: Self.trackpad(of: touch.device as? NSObject),
                position: Point(
                    x: Double(touch.normalizedPosition.x),
                    y: Double(touch.normalizedPosition.y)
                ),
                phase: Reading.Phase(touch.phase),
                size: Size(
                    pointsWide: Double(touch.deviceSize.width),
                    pointsHigh: Double(touch.deviceSize.height)
                )
            )
        }

        // The event's own timestamp: a clock read here is when the callback ran.
        let time = Instant(bridged.timestamp)
        stream(readings, sampling.samples(from: readings, at: time), time)
    }

    /// The stand-in for a touch that reports no device: dropped, it would read as a trackpad
    /// delivering nothing. `nonisolated(unsafe)` because it is only a key, with nothing to race on.
    private nonisolated(unsafe) static let unattributed = NSObject()

    static func trackpad(of device: NSObject?) -> Identity {
        Identity(device ?? unattributed)
    }
}

extension Reading.Phase {
    /// The stream's phase, flag by flag rather than by raw value, which AppKit may renumber.
    init(_ phase: NSTouch.Phase) {
        let pairs: [(NSTouch.Phase, Reading.Phase)] = [
            (.began, .began), (.moved, .moved), (.stationary, .stationary),
            (.ended, .ended), (.cancelled, .cancelled),
        ]
        self = pairs.reduce(into: []) { result, pair in
            if phase.contains(pair.0) { result.insert(pair.1) }
        }
    }
}
