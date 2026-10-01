import Clocks
import Foundation
import Observation
import Recognition

/// The live path, whole: the sensor, engine, timer and event filter, and the one object a page
/// takes. The sensor's report closure calls this object, so it is built here rather than handed in.
/// A press the filter takes is reported from here as a click when its button comes up. Never
/// synthesise the lifts a notice leaves unreported: a resting hand would read as a clean tap.
@MainActor
@Observable
public final class TrackpadMonitor {
    private var recogniser: Recogniser

    @ObservationIgnored private let clock: Scheduling
    @ObservationIgnored private let report: (Outcome) -> Void
    @ObservationIgnored private let notice: (Notice) -> Void
    @ObservationIgnored private let press: (Press) -> Void

    /// The stream's clock read beside the reader's, at one read; kept while the two clocks agree
    /// with it.
    @ObservationIgnored private var anchor: Anchor?

    /// Implicitly unwrapped: its closure captures this object, which has to be whole first.
    @ObservationIgnored private var sensor: TrackpadSensor!

    /// The scroll and press tap beside it; readable for tests.
    @ObservationIgnored let filter = EventFilter()

    /// No default for `thresholds`: an engine judging by values nobody chose cannot be built. The
    /// filter starts with nothing claimed, and `set(claims:)` tells it the rest as bindings move.
    /// `stream`, `pressed` and `notice` pass straight out again; `report` is the one thing decided
    /// here.
    public init(
        thresholds: Thresholds,
        clock: Scheduling,
        stream: @escaping ([Reading], [Sample], Instant) -> Void = { _, _, _ in },
        pressed: @escaping (Press) -> Void = { _ in },
        notice: @escaping (Notice) -> Void = { _ in },
        report: @escaping (Outcome) -> Void
    ) {
        self.recogniser = Recogniser(thresholds: thresholds)
        self.clock = clock
        self.report = report
        self.notice = notice
        self.press = pressed
        self.sensor = TrackpadSensor(
            stream: { [weak self] readings, samples, time in
                // Handed on before the engine reads, so a watcher is never behind what the engine
                // has acted on.
                stream(readings, samples, time)
                self?.reported(samples, at: time)
            },
            pressed: { [weak self] in self?.pressed($0) },
            notice: { [weak self] in self?.heard($0) }
        )
    }

    /// Starts both taps or neither: a sensor without its filter would let a bound swipe scroll and
    /// a bound click click. The filter, created second, is delivered each event first, so a press
    /// reaches the engine from whichever tap saw it; told twice, the engine marks one hand once.
    @discardableResult
    public func start() -> Bool {
        guard sensor.start() else { return false }
        guard filter.start(
            pressed: { [unowned self] in pressed($0) },
            released: { [unowned self] in released(at: $0) }
        ) else {
            sensor.stop()
            return false
        }
        return true
    }

    public func stop() {
        sensor.stop()
        filter.stop()
    }

    // MARK: - The readings

    public var glass: [Stroke] { recogniser.glass }

    /// The gesture being counted and the instant it fires.
    public var pending: PendingGesture? { recogniser.pending }

    /// When `instant` falls on the reader's clock, or now before the first stamped event. The one
    /// sanctioned crossing out of the stream's timebase.
    public func date(of instant: Instant) -> Date {
        anchor?.date(of: instant) ?? Date()
    }

    // MARK: - Reports and the timer

    /// One report from the sensor: the engine reads it, then the filter is told the hand it left on
    /// the glass. Only a report can raise the count: nothing else says fingers are down.
    func reported(_ samples: [Sample], at time: Instant) {
        read(samples, at: time)
        filter.handFingers = recogniser.hand?.fingers ?? 0
    }

    /// Feeds the engine what the stream reported at `time`, rearms the timer, and passes on what
    /// settled. An empty read is time passing, which is what the timer calls.
    func read(_ samples: [Sample], at time: Instant) {
        let now = Date()
        if anchor?.agrees(with: time, at: now) != true {
            anchor = Anchor(instant: time, date: now)
        }
        let outcomes = recogniser.read(samples, at: time)
        // Time passing can take a hand off the glass but never put one on, so a read only lowers
        // the count: a gone hand left standing keeps the tap on and takes the next press.
        filter.handFingers = min(filter.handFingers, recogniser.hand?.fingers ?? 0)

        // The timer first: a report runs whatever the app hangs off it, and the deadline is not
        // that code's to delay.
        if let deadline = recogniser.nextRead {
            // A deadline already past is owed at once.
            clock.schedule(in: max(0, deadline - time), repeats: false) { [weak self] in
                self?.read([], at: deadline)
            }
        } else {
            clock.cancel()
        }

        for outcome in outcomes { report(outcome) }
    }

    /// A press of the trackpad, bound or not: the engine is told, so the hand of a click nobody
    /// bound is never also a tap.
    func pressed(_ press: Press) {
        recogniser.pressed(at: press.at)
        self.press(press)
    }

    /// The button of a press the filter took has come up: reports the click, if the engine answers.
    /// Reported on a later turn of the main actor, never inside the filter's callback: the window
    /// server waits on it, and a slow click could get the tap switched off.
    func released(at time: Instant) {
        let outcomes = recogniser.released(at: time)
        guard !outcomes.isEmpty else { return }
        Task { @MainActor [weak self] in
            for outcome in outcomes { self?.report(outcome) }
        }
    }

    /// Answers the notices the engine and the filter have to hear, then passes every notice on. A
    /// departure is placed on the stream's clock by converting now back through the anchor.
    func heard(_ said: Notice) {
        switch said {
        case .trackpadsForgotten:
            recogniser.forgetTheGlass()
        case .trackpadLeft:
            if let now = anchor?.instant(of: Date()) {
                recogniser.trackpadLeft(at: now)
                // An empty read at that instant arms the timer for when the wait runs out.
                read([], at: now)
            }
        case .tapReenabled:
            // The sensor forgot every touch, so the count its last report left is about nothing.
            filter.handFingers = 0
        case .departuresUnwatched:
            break
        }
        notice(said)
    }

    /// Replaces the thresholds the engine judges by, from the next decision onward. The engine is
    /// told, never asked.
    public func set(thresholds: Thresholds) {
        recogniser.set(thresholds: thresholds)
    }

    /// What the filter takes, from the next scroll or press onward. Told, never asked: the tap is
    /// off while nothing claimed is down, so no event arrives to ask on.
    public func set(claims: Claims) {
        filter.claims = claims
    }

    public var claims: Claims { filter.claims }
}
