import Foundation
import Recognition

/// The raw touch stream, its recognitions and hand-made marks, kept on disk for a person to read.
///
/// `take` runs inside the event tap's callback, and macOS disables a tap whose callback is slow,
/// so nothing is encoded or written here: lines go by value to `Disk`, on a queue of its own.
/// Off, `take` returns before touching anything.
@MainActor
public final class Recording {
    /// Where the files are, so a person can be shown them.
    public var directory: URL { disk.directory }
    /// What the recording is kept inside.
    public var retention: Retention { disk.retention }

    private let disk: Disk

    private var pending: [Line] = []
    /// Numbers for the stream's identities, never reused: a reused number would make two visits
    /// to the glass read as one. Two spaces, so neither has gaps a reader cannot explain.
    private var touches = PermanentNumbering()
    private var trackpads = PermanentNumbering()
    /// Every trackpad's size, by its number, handed over with each batch for new files to state.
    private var sizes: [Int: Size] = [:]
    /// The last instant the stream mentioned, where a mark lands, and the clock's reading when it
    /// arrived, which a mark's delay is measured from.
    private var lastSeen: (instant: Instant, arrived: TimeInterval)?

    /// Hands lines to the disk every `flushInterval`, and exists only while the recording is on.
    private var timer: Task<Void, Never>?
    private let flushInterval: TimeInterval?
    /// Only ever subtracted from itself: the stream's clock runs from somewhere else.
    private let clock: () -> TimeInterval

    /// Nil for `flushingEvery` leaves a test to call `flush`. A crash loses whatever has not been
    /// flushed.
    public init(
        in directory: URL, retention: Retention = Retention(),
        flushingEvery seconds: TimeInterval? = 1,
        clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    ) {
        disk = Disk(in: directory, retention: retention)
        flushInterval = seconds
        self.clock = clock
    }

    /// The app's recording in Application Support, or nil when that cannot be reached. Nothing
    /// else may be written into this directory: `purge` empties it.
    public static func inApplicationSupport(retention: Retention = Retention()) -> Recording? {
        guard let support = try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask,
            appropriateFor: nil, create: false
        ) else { return nil }
        return Recording(in: support.appending(path: "Recordings"), retention: retention)
    }

    /// Switching off writes what is pending and closes the file. Switching on prunes, since files
    /// may have aged past the retention while off.
    public var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            timer?.cancel()
            timer = nil
            if isOn {
                disk.prune()
                startTimer()
            } else {
                // A mark landing on an instant from before a long gap would point into a file
                // that no longer exists.
                lastSeen = nil
                handOn(closing: true)
            }
        }
    }

    /// How much disk the recording is taking right now.
    public func bytes() -> Int { disk.bytes() }

    /// What the stream said at `time`. Only touches move where a mark lands.
    public func take(_ said: TrackpadEvent, at time: Instant) {
        if case let .touches(touches) = said {
            take(touches, at: time)
        } else if let line = Line(said, at: time) {
            append(line)
        }
    }

    /// One report, straight from the event tap's callback, with phases as reported so a changed
    /// engine can replay it. Identities are numbered here so the callback's objects are not kept.
    /// An empty report names no trackpad, so it writes nothing.
    private func take(_ reported: [Touch], at time: Instant) {
        guard isOn else { return }

        lastSeen = (time, clock())

        var written: [Int: [Line.Touches.Touch]] = [:]
        for touch in reported {
            let trackpad = trackpads.number(for: touch.trackpad)
            if sizes[trackpad] == nil { sizes[trackpad] = touch.size }
            written[trackpad, default: []].append(
                Line.Touches.Touch(touch, identity: touches.number(for: touch.identity))
            )
        }
        // A line is about one trackpad, so an event that mentions two becomes two lines.
        for (trackpad, touches) in written.sorted(by: { $0.key < $1.key }) {
            pending.append(.touches(
                Line.Touches(at: time.value, trackpad: trackpad, touches: touches)
            ))
        }
    }

    /// What the engine just concluded, as the monitor reports it.
    public func take(_ event: GestureEvent) {
        guard let line = Line.GestureEvent(event) else { return }
        append(.gestureEvent(line))
    }

    /// Somebody said "look here". It lands on the last instant the stream mentioned, the only
    /// reading of its clock, with how long after it the mark was made.
    public func mark() {
        guard let (time, arrived) = lastSeen else { return }
        append(.mark(.marked(at: time, after: clock() - arrived)))
    }

    private func append(_ line: Line) {
        guard isOn else { return }
        pending.append(line)
    }

    /// Writes what is pending and waits for the disk, leaving the file open. For tests.
    func flush() {
        handOn()
        disk.waitUntilDone()
    }

    /// Writes what is pending, closes the file and waits. Call it on quit, or the last flush
    /// interval of lines is lost.
    public func finish() {
        handOn(closing: true)
        disk.waitUntilDone()
    }

    /// Closes what is open and deletes every file.
    public func purge() {
        pending = []
        lastSeen = nil
        disk.purge()
    }

    /// Hands what is pending to the disk, by value, without waiting for it to be written.
    private func handOn(closing: Bool = false) {
        guard !pending.isEmpty || closing else { return }
        disk.write(pending, stating: sizes, closing: closing)
        pending = []
    }

    private func startTimer() {
        guard let flushInterval else { return }
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(flushInterval))
                guard let self, !Task.isCancelled else { return }
                handOn()
            }
        }
    }
}

/// A number for each key on first sight, and the same number ever after. Deliberately has no way
/// to drop one, so none is handed to a second thing.
private struct PermanentNumbering {
    private var assigned: [AnyHashable: Int] = [:]

    mutating func number(for key: AnyHashable) -> Int {
        if let known = assigned[key] { return known }
        let fresh = assigned.count + 1
        assigned[key] = fresh
        return fresh
    }
}
