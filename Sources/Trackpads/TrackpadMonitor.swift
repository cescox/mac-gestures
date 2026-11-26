import AppKit
import Clocks
import Foundation
import Observation
import Recognition

/// The live path: the sensor, the filter, the engine and the clock that moves it on.
///
/// Every route in goes through `hear(_:at:)` or `advance(to:)`, so none skips a step.
/// Gesture event handlers must not block: a release is read inside the filter's tap callback.
/// Never synthesise unreported lifts: a resting hand would read as a clean tap.
@MainActor
@Observable
public final class TrackpadMonitor {
    private var recogniser: Recogniser

    @ObservationIgnored private let clock: Scheduling
    /// The reader's clock, which the anchor pairs a stamped instant with.
    @ObservationIgnored private let now: @MainActor () -> Date
    @ObservationIgnored private let onGestureEvent: (GestureEvent) -> Void
    @ObservationIgnored private let watch: (TrackpadEvent?, Instant) -> Void

    /// Kept while the two clocks agree with it, and dropped as the Mac goes to sleep.
    @ObservationIgnored private var anchor: Anchor?

    /// Where an unstamped event is placed after a sleep, until the stream stamps another.
    @ObservationIgnored private var lastStamped: Instant?

    /// The sleep observer, and the centre to take it off again.
    @ObservationIgnored private var sleeps: (token: NSObjectProtocol, at: NotificationCenter)?

    /// Whether the filter took the press under way from macOS; a claimed click is the app's only
    /// then. Stored at the press, never read off the release: a tap re-enabled mid-press hands the
    /// release to the sensor.
    @ObservationIgnored private var pressIsTaken = false

    /// Implicitly unwrapped: its closure captures this object, which has to be whole first.
    @ObservationIgnored private var sensor: TrackpadSensor!

    /// Implicitly unwrapped for the sensor's reason; readable for tests.
    @ObservationIgnored private(set) var filter: EventFilter!

    /// No default for `thresholds`: an engine judging by values nobody chose cannot be built.
    ///
    /// `watch` is told after every read, with the event (nil for a deadline) and its instant:
    /// after the engine has read and before any gesture event is passed on.
    public init(
        thresholds: Thresholds,
        clock: Scheduling,
        now: @escaping @MainActor () -> Date = { Date() },
        workspace: NotificationCenter = NSWorkspace.shared.notificationCenter,
        watch: @escaping (TrackpadEvent?, Instant) -> Void = { _, _ in },
        onGestureEvent: @escaping (GestureEvent) -> Void
    ) {
        self.recogniser = Recogniser(thresholds: thresholds)
        self.clock = clock
        self.now = now
        self.onGestureEvent = onGestureEvent
        self.watch = watch
        self.sensor = TrackpadSensor { [weak self] said, time in
            self?.hear(said, at: time, taken: false)
        }
        self.filter = EventFilter { [weak self] said, time in self?.hear(said, at: time, taken: true) }
        // No queue: told on the posting thread, which for the workspace is the main one.
        let token = workspace.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.anchor = nil }
        }
        self.sleeps = (token, workspace)
    }

    isolated deinit {
        if let sleeps { sleeps.at.removeObserver(sleeps.token) }
    }

    /// Starts both taps or neither: a sensor without its filter would let a bound swipe scroll
    /// and a bound click click. The filter, created second, is delivered each event first.
    @discardableResult
    public func start() -> Bool {
        guard sensor.start() else { return false }
        guard filter.start() else {
            sensor.stop()
            return false
        }
        return true
    }

    public func stop() {
        sensor.stop()
        filter.stop()
    }

    /// False once a start could not watch the registry: fingers on a trackpad that leaves then
    /// stay until listening stops.
    public var watchesDepartures: Bool { sensor.watchesDepartures }

    // MARK: - What it publishes

    /// What is on the glass, stroke by stroke: what the pad draws.
    public var strokes: [Stroke] { recogniser.strokes }

    /// The gesture being counted and the instant it fires.
    public var pending: PendingGesture? { recogniser.pending }

    /// When a finger last landed on that trackpad, or nil if none has.
    public func lastLanding(on trackpad: TrackpadNumber) -> Instant? {
        recogniser.lastLanding(on: trackpad)
    }

    /// When `instant` falls on the reader's clock, or now before the first stamped event. The one
    /// sanctioned crossing out of the stream's timebase.
    public func date(of instant: Instant) -> Date {
        anchor?.date(of: instant) ?? now()
    }

    // MARK: - The funnel

    /// What the stream said, placed on its clock and read. `taken` is true for what the filter
    /// tells: a press it took, and that press's release.
    ///
    /// Never place an event ahead of the stream: the engine never lets time run backwards, so
    /// every later report would read at that instant.
    func hear(_ said: TrackpadEvent, at stamped: Instant?, taken: Bool = false) {
        if case .pressed = said { pressIsTaken = taken }
        let time: Instant
        if let stamped {
            let now = now()
            if anchor?.agrees(with: stamped, at: now) != true {
                anchor = Anchor(instant: stamped, date: now)
            }
            time = stamped
            lastStamped = stamped
        } else {
            time = currentInstant
        }
        let concluded = recogniser.read(said, at: time)
        watch(said, time)
        keepInStep(from: time)
        passOn(concluded)
    }

    /// Moves the engine on to the deadline the clock was armed for, finishing as a read does.
    private func advance(to deadline: Instant) {
        let concluded = recogniser.advance(to: deadline)
        watch(nil, deadline)
        keepInStep(from: deadline)
        passOn(concluded)
    }

    /// Now on the stream's clock, through the anchor; failing that the last stamped instant, then
    /// zero.
    private var currentInstant: Instant {
        anchor?.instant(of: now()) ?? lastStamped ?? Instant(0)
    }

    /// Follows every change to the engine, before anything is passed on.
    private func keepInStep(from time: Instant) {
        filter.fingersDown = recogniser.fingersDown
        armTheClock(from: time)
    }

    /// Arms the clock at the engine's deadline, or stops it with none owed. Before anything is
    /// passed on, so the app's handlers cannot delay the deadline.
    private func armTheClock(from time: Instant) {
        guard let deadline = recogniser.deadline else {
            clock.cancel()
            return
        }
        // A deadline already past is owed at once.
        clock.schedule(in: max(0, deadline - time), repeats: false) { [weak self] in
            self?.advance(to: deadline)
        }
    }

    /// Passes each gesture event on, in order, less a claimed click whose press macOS was shown.
    /// That happens when a finger's report lands in the press's own frame, after the filter let
    /// the press through: passed on, it would run beside macOS's own click.
    private func passOn(_ concluded: [GestureEvent]) {
        for event in concluded where !isClickMacOSAlreadyMade(event) { onGestureEvent(event) }
    }

    /// Whether the event fires a click the app claims for a press the filter let through to macOS.
    private func isClickMacOSAlreadyMade(_ event: GestureEvent) -> Bool {
        guard !pressIsTaken, let gesture = event.fired, case .click = gesture.kind else {
            return false
        }
        return claims.takesPresses(of: gesture.fingers)
    }

    /// Replaces the thresholds from the next decision onward, and passes on what could not
    /// survive the change.
    public func set(thresholds: Thresholds) {
        let concluded = recogniser.set(thresholds: thresholds)
        // Regrouping can change the fingers down and the deadline, with no report to say so.
        keepInStep(from: currentInstant)
        passOn(concluded)
    }

    /// What the filter takes, from the next scroll or press onward.
    public var claims: Claims {
        get { filter.claims }
        set { filter.claims = newValue }
    }
}
