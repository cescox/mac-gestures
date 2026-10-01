import Foundation
import Recognition

public extension Recording {
    /// Writes the raw stream into a recording as it arrives, and keeps the recording inside its
    /// retention. Nothing is encoded or written where readings arrive: `take` runs in the event
    /// tap's callback, and macOS disables a tap whose callback is slow. Numbers standing in for
    /// identities are handed out once and never reused, so no number ever reaches a second thing.
    final class Writer: @unchecked Sendable {
        private let recording: Recording

        /// Everything the callback touches, and nothing that touches the disk: held for a lookup
        /// and an append, never across a write.
        private let lock = NSLock()
        private var on = false
        private var pending: [Line] = []
        /// Two number spaces, so a gap in one never shows where the other took a number. Permanent:
        /// a number dropped and handed out again would tell a reader that two visits to the glass
        /// were one, or one was two.
        private var touches = Numbering.Permanent()
        private var trackpads = Numbering.Permanent()
        /// Every trackpad this writer has seen and how big it is, keyed on the wire's number. Kept
        /// so each file can restate them as it opens.
        private var sizes: [Int: Size] = [:]
        /// The last instant the stream mentioned, where a manual mark lands, and the clock's
        /// reading when it arrived, which a mark's delay is measured from.
        private var lastSeen: (instant: Instant, arrived: TimeInterval)?

        /// Everything the disk touches. Reached only from `queue`.
        private let queue = DispatchQueue(label: "recording")
        private var handle: FileHandle?
        private var open: URL?
        /// The instant the open file runs from, so its times are its own: it belongs to the file,
        /// not the writer.
        private var origin: Instant?
        private var written = 0
        /// Which trackpads the open file has already stated the size of. Queue-side only, emptied
        /// with the file.
        private var declared: Set<Int> = []
        private var timer: DispatchSourceTimer?
        /// Only ever subtracted from itself, never compared to the stream's clock. A test sets it.
        private let clock: () -> TimeInterval

        /// A nil `flushingEvery` leaves the caller to flush, as a test wants; the app takes the
        /// default.
        public init(
            _ recording: Recording, flushingEvery seconds: TimeInterval? = 1,
            clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
        ) {
            self.recording = recording
            self.clock = clock
            guard let seconds else { return }
            let timer = DispatchSource.makeTimerSource(queue: queue)
            timer.schedule(deadline: .now() + seconds, repeating: seconds)
            timer.setEventHandler { [weak self] in self?.drain() }
            timer.resume()
            self.timer = timer
        }

        deinit {
            timer?.cancel()
        }

        /// What the recording is kept inside, answered here so the writer is the one object the app
        /// holds.
        public var retention: Retention { recording.retention }

        public func bytes() -> Int { recording.bytes() }

        public var directory: URL { recording.directory }

        /// Whether anything is being kept: General's Record Touches.
        public var isOn: Bool {
            get { lock.withLock { on } }
            set {
                lock.withLock {
                    on = newValue
                    // A mark on an instant from before a long gap would point into a file that no
                    // longer exists.
                    if !newValue { lastSeen = nil }
                }
                // Off writes what was buffered and closes. On prunes instead: what is on disk may
                // have aged past the retention while it was off.
                queue.async { [weak self] in
                    guard let self else { return }
                    if newValue { recording.prune(keeping: open) } else { drain() }
                }
            }
        }

        /// What the stream said at one instant, straight from the event tap's callback. The phase
        /// is kept as reported, so a span of a recording can replay through a changed `Sampling`.
        /// Identities are numbered here because the objects are the callback's, not to be held on
        /// to. No readings, no line: an empty report names no trackpad.
        public func take(_ readings: [Reading], at time: Instant) {
            lock.lock()
            defer { lock.unlock() }
            guard on else { return }

            lastSeen = (time, clock())

            // The size is only noted here: which file has yet to state it is the writing side's
            // question.
            var written: [Int: [Line.Report.Touch]] = [:]
            for reading in readings {
                let trackpad = trackpads.number(for: reading.trackpad)
                if sizes[trackpad] == nil { sizes[trackpad] = reading.size }
                written[trackpad, default: []].append(Line.Report.Touch(
                    identity: touches.number(for: reading.identity),
                    phase: Line.word(for: reading.phase),
                    x: Line.position(reading.position.x),
                    y: Line.position(reading.position.y)
                ))
            }
            // One report per trackpad, in number order: an event mentioning two would be two
            // complete reports, not one line nothing downstream could read.
            for (trackpad, touches) in written.sorted(by: { $0.key < $1.key }) {
                pending.append(.report(
                    Line.Report(at: time.value, trackpad: trackpad, touches: touches)
                ))
            }
        }

        /// Writes what the engine just settled as a line, at the instant it settled. Respelled in
        /// the wire's own words, so a rename in `Recognition` does not change the file. A click is
        /// a mark of its own: the wire does not carry the button, so replay never yields one.
        public func mark(_ outcome: Outcome) {
            switch outcome {
            case let .accepted(tap, at):
                append(Line.Mark(at: at.value, mark: "tap", fingers: tap.fingers))
            case let .refused(stroke, at):
                append(Line.Mark(
                    at: at.value, mark: "travelled",
                    reason: String(format: "%.1f mm", stroke.travel.value)
                ))
            case let .fired(.click(fingers), at):
                append(Line.Mark(at: at.value, mark: "click", fingers: fingers))
            case let .fired(.taps(fingers, count), at):
                append(Line.Mark(at: at.value, mark: "gesture", fingers: fingers, taps: count))
            case let .fired(.swipe(fingers, direction), at):
                append(Line.Mark(
                    at: at.value, mark: "gesture", fingers: fingers, direction: direction.rawValue
                ))
            }
        }

        /// The trackpad's button going down, written whether or not anything is bound to it. Not an
        /// instant of the touches, so it does not move where a mark lands.
        public func take(_ press: Press) {
            append(.press(Line.Press(
                at: press.at.value, button: press.button, clicks: press.clicks, flags: press.flags
            )))
        }

        /// Somebody said "look here". Lands on the last instant the stream mentioned, not on now,
        /// with the delay since that report beside it. Nothing is written before the stream has
        /// spoken.
        public func mark() {
            let now = clock()
            guard let (time, arrived) = lock.withLock({ lastSeen }) else { return }
            append(Line.Mark(
                at: time.value, mark: "marked", after: ((now - arrived) * 1000).rounded() / 1000
            ))
        }

        private func append(_ marked: Line.Mark) {
            append(.mark(marked))
        }

        private func append(_ line: Line) {
            lock.lock()
            defer { lock.unlock() }
            guard on else { return }
            pending.append(line)
        }

        /// Writes what is buffered, now. A test calls it instead of owning a timer.
        public func flush() {
            queue.sync { drain() }
        }

        /// Closes the file first, so nothing writes into an inode the directory no longer names.
        public func purge() {
            lock.withLock {
                pending = []
                lastSeen = nil
            }
            queue.sync {
                close()
                recording.purge()
            }
        }

        // MARK: - On the queue

        private func drain() {
            lock.lock()
            let batch = pending
            let known = sizes
            let running = on
            pending = []
            lock.unlock()

            if let first = batch.first {
                write(batch, from: first.at, declaring: known)
            }
            if !running { close() }
        }

        private func write(
            _ batch: [Line], from first: Instant,
            declaring known: [Int: Size]
        ) {
            if handle == nil { openFile(from: first) }
            guard let handle, let origin else { return }

            var data = Data()
            // Every trackpad is declared before the lines that stand on it, so a reader going
            // forward never meets a trackpad number it has no size for.
            for (trackpad, size) in known.sorted(by: { $0.key < $1.key })
            where !declared.contains(trackpad) {
                declared.insert(trackpad)
                let stated = Line.Trackpad(
                    at: first.value, height: Line.millimetres(size.height),
                    trackpad: trackpad, width: Line.millimetres(size.width)
                )
                guard var line = try? Line.data(of: stated.running(from: origin))
                else { continue }
                line.append(0x0A)
                data += line
            }
            for line in batch {
                guard let encoded = try? Line.data(of: line.running(from: origin)) else { continue }
                data += encoded
                data.append(0x0A)
            }
            handle.write(data)
            written += data.count

            // Pruning right after a rotation keeps the recording inside its retention.
            if written >= recording.retention.fileBytes {
                close()
                recording.prune()
            } else {
                recording.prune(keeping: open)
            }
        }

        /// Opens a file running from `first`, the earliest instant it will hold. The name is the
        /// recording's only wall clock; a span cut out of the file carries none of it.
        private func openFile(from first: Instant) {
            try? FileManager.default.createDirectory(
                at: recording.directory, withIntermediateDirectories: true
            )
            let now = Date()
            let url = recording.directory.appending(path: Recording.name(openedAt: now))
            FileManager.default.createFile(atPath: url.path(percentEncoded: false), contents: nil)
            guard let opened = try? FileHandle(forWritingTo: url),
                  (try? opened.seekToEnd()) != nil
            else { return }

            handle = opened
            self.open = url
            origin = first
            written = 0
        }

        private func close() {
            try? handle?.close()
            handle = nil
            open = nil
            origin = nil
            written = 0
            declared = []
        }

    }
}
