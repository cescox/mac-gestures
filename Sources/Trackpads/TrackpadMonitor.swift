import Clocks
import Foundation
import Observation
import Recognition

/// The live path, whole: it holds the sensor, the engine and the timer, and is the one object a
/// page takes. It builds the sensor itself, since the sensor's report closure calls this object. A
/// notice is silence and gets no answer here: never synthesise the lifts it left unreported, or a
/// hand resting when the stream died would read as a clean tap.
@MainActor
@Observable
public final class TrackpadMonitor {
    private var recogniser: Recogniser

    @ObservationIgnored private let clock: Scheduling
    @ObservationIgnored private let report: (Outcome) -> Void

    /// The stream's clock read beside the reader's, at the last read. What `date(of:)` converts
    /// through.
    @ObservationIgnored private var anchor: (instant: Instant, date: Date)?

    @ObservationIgnored private var sensor: TrackpadSensor!

    /// No default for `thresholds`: an engine judging by values nobody chose cannot be built.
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
        self.sensor = TrackpadSensor(
            report: { [weak self] readings, samples, time in
                // Handed on before the engine reads, so a watcher is never behind what the engine
                // has acted on.
                stream(readings, samples, time)
                self?.read(samples, at: time)
            },
            notice: notice
        )
    }

    @discardableResult
    public func start() -> Bool { sensor.start() }

    public func stop() { sensor.stop() }

    // MARK: - The readings

    public var glass: [Contact] { recogniser.glass }

    /// The gesture being counted and the instant it fires.
    public var pending: PendingGesture? { recogniser.pending }

    /// Asked of the sensor rather than held here, so there is nothing to go stale.
    public var sizes: [TrackpadNumber: Size] { sensor.sizes }

    /// When `instant` falls on the reader's clock, or now before the first stamped event. The one
    /// sanctioned crossing out of the stream's timebase.
    public func date(of instant: Instant) -> Date {
        guard let anchor else { return Date() }
        return anchor.date.addingTimeInterval(instant - anchor.instant)
    }

    // MARK: - The one door

    /// Feeds the engine what the stream reported at `time`, rearms the timer, and passes on what
    /// settled. An empty read is time passing, which is what the timer calls.
    public func read(_ samples: [Sample], at time: Instant) {
        anchor = (time, Date())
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

    /// Replaces the thresholds the engine judges by, from the next decision onward. The engine is
    /// told, never asked.
    public func set(thresholds: Thresholds) {
        recogniser.set(thresholds: thresholds)
    }

}
