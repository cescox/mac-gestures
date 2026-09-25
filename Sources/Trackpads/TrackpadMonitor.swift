import Clocks
import Foundation
import Observation
import Recognition

/// The live path, whole: the sensor, engine, timer and event filter, and the one object a page
/// takes. The sensor's report closure calls this object, so it is built here rather than handed in.
/// Never synthesise the lifts a notice leaves unreported: a hand resting when the stream died would
/// read as a clean tap. Notices that end the stream's speech are told to the engine.
@MainActor
@Observable
public final class TrackpadMonitor {
    private var recogniser: Recogniser

    @ObservationIgnored private let clock: Scheduling
    @ObservationIgnored private let report: (Outcome) -> Void
    @ObservationIgnored private let notice: (Notice) -> Void

    /// The stream's clock read beside the reader's, at one read; kept while the two clocks agree
    /// with it.
    @ObservationIgnored private var anchor: (instant: Instant, date: Date)?

    /// How far the two clocks may read apart before the pair is re-read. Wider than a report's
    /// latency, far narrower than a sleep. Not private, so a test can pin the line.
    static let anchorTolerance: TimeInterval = 0.05

    /// Implicitly unwrapped: their closures capture this object, which has to be whole first.
    @ObservationIgnored private var sensor: TrackpadSensor!
    @ObservationIgnored private var filter: EventFilter!

    /// No default for `thresholds`: an engine judging by values nobody chose cannot be built. The
    /// filter starts with nothing claimed, and `set(claimed:)` tells it the rest as bindings move.
    /// `stream` and `notice` pass straight out again; `report` is the one thing this object
    /// decides.
    public init(
        thresholds: Thresholds,
        clock: Scheduling,
        stream: @escaping ([Reading], [Sample], Instant) -> Void = { _, _, _ in },
        notice: @escaping (Notice) -> Void = { _ in },
        report: @escaping (Outcome) -> Void
    ) {
        self.recogniser = Recogniser(thresholds: thresholds)
        self.clock = clock
        self.report = report
        self.notice = notice
        let sensor = TrackpadSensor(
            report: { [weak self] readings, samples, time in
                // Handed on before the engine reads, so a watcher is never behind what the engine
                // has acted on.
                stream(readings, samples, time)
                self?.read(samples, at: time)
                self?.filter.followTheGlass()
            },
            notice: { [weak self] in self?.heard($0) }
        )
        self.sensor = sensor
        // The sensor, not this: the filter asks for the count and holds nothing back.
        self.filter = EventFilter(touchesDown: { sensor.touchesDown })
    }

    /// Starts both taps or neither: a sensor without its filter lets a bound swipe scroll, and one
    /// left running after a refusal draws contacts under a readout saying the app is not listening.
    /// False makes `Listening` try again, and a retry builds both taps afresh.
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

    // MARK: - The readings

    public var glass: [Stroke] { recogniser.glass }

    /// The gesture being counted and the instant it fires.
    public var pending: PendingGesture? { recogniser.pending }

    /// When `instant` falls on the reader's clock, or now before the first stamped event. The one
    /// sanctioned crossing out of the stream's timebase.
    public func date(of instant: Instant) -> Date {
        guard let anchor else { return Date() }
        return anchor.date.addingTimeInterval(instant - anchor.instant)
    }

    /// `date(of:)` run backwards through the same pair. Nil before the first read.
    private func instant(of date: Date) -> Instant? {
        anchor.map { $0.instant + date.timeIntervalSince($0.date) }
    }

    // MARK: - The one door

    /// Feeds the engine what the stream reported at `time`, rearms the timer, and passes on what
    /// settled. An empty read is time passing, which is what the timer calls.
    public func read(_ samples: [Sample], at time: Instant) {
        let now = Date()
        if anchor == nil || abs(now.timeIntervalSince(date(of: time))) > Self.anchorTolerance {
            anchor = (time, now)
        }
        let outcomes = recogniser.read(samples, at: time)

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

    /// Answers the two notices the engine has to hear, then passes every notice on. A departure is
    /// placed on the stream's clock by converting now back through the anchor.
    func heard(_ said: Notice) {
        switch said {
        case .trackpadsForgotten:
            recogniser.forgetTheGlass()
        case .trackpadLeft:
            if let now = instant(of: Date()) {
                recogniser.trackpadLeft(at: now)
                // An empty read at that instant arms the timer for when the wait runs out.
                read([], at: now)
            }
        case .tapReenabled, .departuresUnwatched:
            break
        }
        notice(said)
    }

    /// Replaces the thresholds the engine judges by, from the next decision onward. The engine is
    /// told, never asked.
    public func set(thresholds: Thresholds) {
        recogniser.set(thresholds: thresholds)
    }

    /// What the filter takes, from the next scroll onward. Told, never asked: the tap is off while
    /// nothing is claimed, so no scroll arrives to ask on.
    public func set(claimed: Set<Int>) {
        filter.claimed = claimed
    }
}
