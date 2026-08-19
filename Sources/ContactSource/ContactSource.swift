import AppKit
import CoreGraphics
import Foundation
import Frames

/// A fact about the stream, stated for the app to act on or to word for someone.
/// `.trackpadsForgotten` has to be acted on, not merely reported: anything keyed on a dropped
/// number is state about nothing.
public enum Notice: Equatable, Sendable {
    /// The system switched the tap off and it has been switched back on. Contacts that
    /// lifted while it was off were never reported.
    case tapReenabled
    /// Every trackpad's number was dropped, and every contact's with it. Stated as the fact rather
    /// than its cause: a trackpad left the registry, or the source was stopped.
    case trackpadsForgotten
    case departuresUnwatched
}

/// The gesture event family: which member carries a frame is undocumented, so all are tapped.
private let gestureEventTypes: [NSEvent.EventType] = [
    .rotate, .beginGesture, .endGesture, .gesture, .magnify, .swipe, .smartMagnify,
]

/// One touch as the stream reports it, before anything has been decided about it. Decisions live
/// in `frames(from:at:)`, which a test can reach without a trackpad.
struct Reading {
    let identity: NSObject
    let device: NSObject?
    let position: Point
    let phase: NSTouch.Phase
    let size: Size
}

/// The only code that touches Apple's touch APIs: a listen-only `CGEventTap` over the gesture
/// events, read with `allTouches()`. Listen-only keeps the permission at Input Monitoring; a
/// `.defaultTap` would ask for a different privilege.
@MainActor
public final class ContactSource {
    // `nonisolated(unsafe)` because `deinit` is not isolated and must take these out of the loop.
    private nonisolated(unsafe) var tap: CFMachPort?
    private nonisolated(unsafe) var runLoopSource: CFRunLoopSource?

    private let report: (Frame) -> Void
    private let notice: (Notice) -> Void

    /// A lift is reported, then its number dropped. A trackpad announces nothing in the touch
    /// stream, so its departure comes from the registry (see `departures`).
    private var contacts = Numbering()
    private var trackpads = Numbering()

    private var departures: TrackpadDepartures?

    /// Stands in for a touch reporting no `device`: dropping it would read downstream as a
    /// trackpad that delivers nothing.
    private static let unattributedTrackpad = NSObject()

    /// Bound for the life of the source, not in `start`: a notice can come before any tap exists,
    /// and a rebinding `start` would quietly drop a second caller's closures.
    public init(
        report: @escaping (Frame) -> Void,
        notice: @escaping (Notice) -> Void = { _ in }
    ) {
        self.report = report
        self.notice = notice
    }

    /// Creates the tap. False means it could not be created, as when Input Monitoring is not
    /// granted; true on a source already running, which a retrying caller needs to hear.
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
                        let source = Unmanaged<ContactSource>.fromOpaque(context).takeUnretainedValue()
                        switch type {
                        case .tapDisabledByTimeout, .tapDisabledByUserInput: source.resume()
                        default: source.handle(event)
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

        departures = TrackpadDepartures { [weak self] in self?.forgetTrackpads() }
        if departures == nil { notice(.departuresUnwatched) }
        return true
    }

    /// Tears the tap down and forgets every number with it. Nothing watches the registry while
    /// stopped, so a trackpad that returns would come back under a number never dropped.
    /// Announced like a departure, so the app answers through the route it already has.
    public func stop() {
        tearDown()
        departures = nil
        forgetTrackpads()
    }

    /// Takes the tap out of the run loop. The callback holds an unretained pointer back to here,
    /// so a dropped source would otherwise be called into at frame rate.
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

    /// Re-enables the tap after the system switched it off, and forgets every contact. A dead tap
    /// reads like a trackpad nobody is touching; a lift during the gap was never reported, so its
    /// number would stand for a finger long gone.
    func resume() {
        // Unconditional, and before the tap: the gap happened whether or not the tap comes back.
        contacts.forgetAll()

        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: true)
        notice(.tapReenabled)
    }

    /// Forgets every trackpad's number, and every contact's with it. A departure cannot be tied to
    /// one `NSTouch.device`, so any departure clears all; a trackpad in use re-announces itself on
    /// its next contact. Contacts go as in `resume`: a departing trackpad never reports a lift.
    func forgetTrackpads() {
        trackpads.forgetAll()
        contacts.forgetAll()
        notice(.trackpadsForgotten)
    }

    private func handle(_ event: CGEvent) {
        guard let bridged = NSEvent(cgEvent: event) else { return }
        let touches = bridged.allTouches()
        guard !touches.isEmpty else { return }

        let readings = touches.compactMap { touch -> Reading? in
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

        // The event carries its own timestamp; a clock read here would be when this callback ran.
        for frame in frames(from: readings, at: bridged.timestamp) { report(frame) }
    }

    /// One frame per trackpad, in trackpad order. A lift's number is dropped only once the frame
    /// carrying it is built.
    func frames(from readings: [Reading], at time: TimeInterval) -> [Frame] {
        var byTrackpad: [Int: (size: Size, contacts: [Contact])] = [:]
        var lifted: [NSObject] = []

        for reading in readings {
            // `.touching` is AppKit's began|moved|stationary union: this asks whether any bit is on
            // the glass, where `contains` would ask for all three.
            let phase: Contact.Phase = reading.phase.intersection(.touching).isEmpty ? .lifted : .down
            if phase == .lifted { lifted.append(reading.identity) }

            let contact = Contact(
                number: ContactNumber(value: contacts.number(for: reading.identity)),
                position: reading.position,
                phase: phase
            )
            let trackpad = trackpads.number(for: reading.device ?? Self.unattributedTrackpad)
            byTrackpad[trackpad, default: (reading.size, [])].contacts.append(contact)
        }

        for identity in lifted { contacts.forget(identity) }

        return byTrackpad.sorted { $0.key < $1.key }.map { trackpad, entry in
            Frame(
                trackpad: TrackpadNumber(value: trackpad),
                size: entry.size,
                time: time,
                contacts: entry.contacts.sorted { $0.number.value < $1.number.value }
            )
        }
    }
}
