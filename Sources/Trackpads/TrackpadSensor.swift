import AppKit
import CoreGraphics
import Foundation
import Recognition

/// The gesture event family. Which member carries a given touch is undocumented, so the whole
/// family is tapped.
private let gestureEventTypes: [NSEvent.EventType] = [
    .rotate, .beginGesture, .endGesture, .gesture, .magnify, .swipe, .smartMagnify,
]

/// One touch as the stream reports it, before anything has been decided about it. Public as the
/// seam anything watching the raw stream is written at. The phase is the stream's own: collapsing
/// it is a decision a watcher could never replay differently.
public struct Reading {
    public let identity: NSObject
    /// Nil when the touch reports no device. Not handed out: `trackpad` is what a numbering asks
    /// for, so the stand-in is chosen once rather than at each caller.
    let device: NSObject?
    public let position: Point
    public let phase: NSTouch.Phase
    public let size: Size

    /// The trackpad this touch is on, or one stand-in where it reported no device: a dropped touch
    /// reads downstream as a trackpad that delivers nothing. Answered here so the sensor and a
    /// recording number the same things.
    public var trackpad: NSObject { device ?? Self.unattributed }

    /// `nonisolated(unsafe)`: it is only a key, compared by `isEqual:` and hashed by address, with
    /// nothing on it to race over.
    private nonisolated(unsafe) static let unattributed = NSObject()

    public init(
        identity: NSObject, device: NSObject?, position: Point, phase: NSTouch.Phase, size: Size
    ) {
        self.identity = identity
        self.device = device
        self.position = position
        self.phase = phase
        self.size = size
    }
}

/// The only code that touches Apple's touch APIs: a listen-only `CGEventTap` over the gesture
/// events, read with `allTouches()`. It decides nothing. Listen-only keeps the cheaper privilege: a
/// `.defaultTap` may alter events, which is a different grant and a different argument with App
/// Review.
@MainActor
public final class TrackpadSensor {
    // `nonisolated(unsafe)` because `deinit` is not isolated and must take these out of the loop.
    private nonisolated(unsafe) var tap: CFMachPort?
    private nonisolated(unsafe) var runLoopSource: CFRunLoopSource?

    private let report: ([Reading], [Sample], Instant) -> Void
    private let notice: (Notice) -> Void

    /// A touch is one thing the stream tracks; a trackpad is one piece of hardware. A touch goes
    /// stale on its own, which is why only its numbering expires: a trackpad's departure comes from
    /// the registry, through `departures`.
    private var touches = Numbering.Expiring()
    private var trackpads = Numbering()

    /// How big each trackpad the stream has mentioned is. Kept because a pad drawing one trackpad's
    /// glass has no sample in hand, and a `TrackpadNumber` never joins to the registry's
    /// `Trackpad`. Cleared with the numbers.
    public private(set) var sizes: [TrackpadNumber: Size] = [:]

    private var departures: TrackpadWatch?

    /// How long a touch is remembered after the stream last mentioned it: the ceiling on how long a
    /// finger may rest. Unreported for longer, it comes back with a fresh number as a new tap
    /// candidate. Too long, and one finger inherits another's number.
    private static let touchMemory: TimeInterval = 2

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

        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                if let context {
                    // The source is on the main run loop: this runs on the main thread.
                    MainActor.assumeIsolated {
                        let sensor = Unmanaged<TrackpadSensor>.fromOpaque(context).takeUnretainedValue()
                        switch type {
                        case .tapDisabledByTimeout, .tapDisabledByUserInput: sensor.resume()
                        default: sensor.handle(event)
                        }
                    }
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }

        tap = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)

        departures = TrackpadWatch(.departed) { [weak self] in self?.forgetTrackpads() }
        if departures == nil { notice(.departuresUnwatched) }
        return true
    }

    /// Tears the tap down and forgets every number with it. `start` builds a fresh one. Nothing
    /// watches the registry while stopped, so a trackpad that left and returned meanwhile would
    /// come back under a number never dropped. Announced, as a departure is.
    public func stop() {
        tearDown()
        departures = nil
        forgetTrackpads()
    }

    /// The source's callback holds an unretained pointer back here: without this, dropping the
    /// sensor leaves the system calling into freed memory at the rate the stream reports.
    deinit {
        tearDown()
    }

    /// Nonisolated because `deinit` is the other caller and is not isolated.
    private nonisolated func tearDown() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        if let tap { CFMachPortInvalidate(tap) }
        runLoopSource = nil
        tap = nil
    }

    /// Re-enables the tap after the system switched it off, and forgets every touch. macOS disables
    /// a tap whose callback is slow, or on certain user input, and never re-enables it; a dead tap
    /// reads like a trackpad nobody is touching. A lift in the dead window was never reported, so
    /// its number would stand for a finger long gone.
    func resume() {
        // Unconditional, and before the tap: the gap happened whether or not the tap comes back.
        touches.forgetAll()

        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        notice(.tapReenabled)
    }

    /// Forgets every trackpad's number, and every touch's with it. Any departure clears them all:
    /// it cannot be tied to an `NSTouch.device`, and a trackpad in use re-announces itself on its
    /// next touch, at the cost of one retapped tap. The touches go too: a touch on the departing
    /// trackpad will never report its lift.
    func forgetTrackpads() {
        trackpads.forgetAll()
        touches.forgetAll()
        sizes.removeAll()
        notice(.trackpadsForgotten)
    }

    private func handle(_ event: CGEvent) {
        guard let bridged = NSEvent(cgEvent: event) else { return }
        // One event's worth of what the stream reported, not `touches`, the numbering.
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
        report(readings, samples(from: readings, at: time), time)
    }

    /// What the stream said, in the engine's own words. A touch too old to still be itself is
    /// retired before anything is numbered. A touch outlives its lift, since the trackpad ends and
    /// begins it again while the finger stays put. Public so readings replay through it; scoring
    /// does not, so a replayed touch keeps its number.
    public func samples(from readings: [Reading], at time: Instant) -> [Sample] {
        touches.forgetAnythingNotSeen(since: time - Self.touchMemory)

        return readings.map { reading in
            // `.touching` is AppKit's own began|moved|stationary union, so this asks whether any
            // bit is still on the glass; `contains` would ask for all three.
            let phase: Sample.Phase =
                reading.phase.intersection(.touching).isEmpty ? .lifted : .down
            let trackpad = TrackpadNumber(value: trackpads.number(for: reading.trackpad))
            sizes[trackpad] = reading.size

            return Sample(
                touch: Touch(value: touches.number(for: reading.identity, at: time)),
                trackpad: trackpad,
                position: reading.size.position(of: reading.position),
                phase: phase,
                size: reading.size
            )
        }
    }
}
