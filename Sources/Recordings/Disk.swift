import Foundation
import os
import Recognition

extension Recording {
    /// A recording's directory of files, written and pruned on a queue of its own. Pruning
    /// deletes whole files from the oldest end.
    ///
    /// `@unchecked` because every mutable property is touched only on `queue`; keep it that way.
    /// `files()` and `bytes()` read only the directory, so they answer from any thread.
    final class Disk: @unchecked Sendable {
        let directory: URL
        let retention: Retention

        private let queue = DispatchQueue(label: "recording")
        private var handle: FileHandle?
        /// The instant the open file's times run from; lines arrive in the stream's own times.
        private var origin: Instant?
        /// Bytes in the open file: where a failed write is cut back to.
        private var written = 0
        /// Trackpads whose size the open file has already stated.
        private var declared: Set<Int> = []
        /// Lines the disk refused, which go ahead of the next batch.
        private var unwritten: [Line] = []

        init(in directory: URL, retention: Retention) {
            self.directory = directory
            self.retention = retention
        }

        // MARK: - Handed to the queue

        /// Writes `batch` after anything the disk refused before, first stating every size the
        /// open file has not.
        func write(_ batch: [Line], stating sizes: [Int: Size], closing: Bool) {
            queue.async { [self] in
                append(batch, stating: sizes)
                if closing { close() }
            }
        }

        /// Deletes what the retention no longer covers: too old first, then oldest first until
        /// the size cap leaves room for one whole file.
        ///
        /// Age runs from a file's last write, never its name: a file slower to fill than the
        /// retention would be deleted as it closed.
        func prune() {
            queue.async { [self] in pruneNow() }
        }

        /// Closes the open file, then deletes every file, before returning. Closed first, or
        /// writes would go on into an inode the directory no longer names.
        func purge() {
            queue.sync { [self] in
                close()
                unwritten = []
                for file in files() { try? FileManager.default.removeItem(at: file.url) }
            }
        }

        /// Returns once everything already handed over has been done.
        func waitUntilDone() {
            queue.sync {}
        }

        // MARK: - On the queue

        private func append(_ batch: [Line], stating sizes: [Int: Size]) {
            let lines = unwritten + batch
            guard let first = lines.first else { return }
            let origin = self.origin ?? first.at

            // Sizes before the lines that use them: a reader must never meet an unsized trackpad.
            let stating = sizes.filter { !declared.contains($0.key) }.sorted { $0.key < $1.key }
            var data = Data()
            for (trackpad, size) in stating {
                let stated = Line.Trackpad(size, trackpad: trackpad, at: first.at)
                guard let encoded = try? Line.data(of: stated.running(from: origin))
                else { continue }
                data += encoded
                data.append(0x0A)
            }
            for line in lines {
                guard let encoded = try? Line.data(of: line.running(from: origin)) else { continue }
                data += encoded
                data.append(0x0A)
            }

            do {
                let handle = try handle ?? open(runningFrom: origin)
                try handle.write(contentsOf: data)
            } catch {
                // Cut back a partial write, so a broken line can only be a file's last.
                try? handle?.truncate(atOffset: UInt64(written))
                keep(lines, encodedIn: data.count, refusedBecause: error)
                return
            }
            unwritten = []
            declared.formUnion(stating.map(\.key))
            written += data.count

            // Prune as each file fills: the cap reserves a whole file's room for the open one.
            if written >= retention.fileBytes {
                close()
                pruneNow()
            }
        }

        /// Keeps lines the disk refused for the next batch, up to a file's worth; past that they
        /// are dropped and logged rather than held without end.
        private func keep(_ lines: [Line], encodedIn bytes: Int, refusedBecause error: any Error) {
            guard bytes >= retention.fileBytes else {
                unwritten = lines
                return
            }
            unwritten = []
            Self.log.error("""
                Dropped \(lines.count) recorded lines the disk refused: \
                \(String(describing: error), privacy: .public)
                """)
        }

        /// Opens a file running from `origin`, the earliest instant it will hold. Its name is
        /// the recording's only wall-clock time.
        private func open(runningFrom origin: Instant) throws -> FileHandle {
            let manager = FileManager.default
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appending(path: Self.name(openedAt: Date()))
            guard manager.createFile(atPath: url.path(percentEncoded: false), contents: nil) else {
                throw CocoaError(.fileWriteUnknown, userInfo: [NSURLErrorKey: url])
            }
            let opened = try FileHandle(forWritingTo: url)
            handle = opened
            self.origin = origin
            written = 0
            return opened
        }

        private func close() {
            try? handle?.close()
            handle = nil
            origin = nil
            written = 0
            declared = []
        }

        /// `prune`, already on the queue. Never call it with a file open: deleting that file
        /// would send the next flush into an inode nothing can find.
        private func pruneNow() {
            var kept: [File] = []
            let oldest = Date(timeIntervalSinceNow: -Double(retention.days) * 24 * 60 * 60)
            for file in files() {
                if file.lastWritten < oldest {
                    try? FileManager.default.removeItem(at: file.url)
                } else {
                    kept.append(file)
                }
            }

            var total = kept.reduce(retention.fileBytes) { $0 + $1.bytes }
            for file in kept where total > retention.bytes {
                try? FileManager.default.removeItem(at: file.url)
                total -= file.bytes
            }
        }

        private static let log = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "Recordings", category: "recording")

        // MARK: - Read from any thread

        /// How much disk the recording is taking right now.
        func bytes() -> Int {
            files().reduce(0) { $0 + $1.bytes }
        }

        /// One file in the recording, and what a cap is applied from.
        struct File {
            let url: URL
            /// The file system's modification date.
            let lastWritten: Date
            let bytes: Int
        }

        /// Every file in the recording, oldest first.
        func files() -> [File] {
            let keys: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey]
            let found = (try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: Array(keys)
            )) ?? []
            return found
                .filter { $0.pathExtension == Self.fileExtension && Self.opened(from: $0) != nil }
                .compactMap { url in
                    let values = try? url.resourceValues(forKeys: keys)
                    guard let lastWritten = values?.contentModificationDate else { return nil }
                    return File(url: url, lastWritten: lastWritten, bytes: values?.fileSize ?? 0)
                }
                .sorted { $0.url.lastPathComponent < $1.url.lastPathComponent }
        }

        private static let fileExtension = "jsonl"

        /// Named for when it was opened, so sorting the names sorts the files. Dashes, not
        /// colons, which Finder shows as slashes.
        static func name(openedAt opened: Date) -> String {
            "\(naming.string(from: opened)).\(fileExtension)"
        }

        static func opened(from url: URL) -> Date? {
            naming.date(from: url.deletingPathExtension().lastPathComponent)
        }

        /// UTC and a fixed locale, so a name reads and sorts the same on any machine.
        private static let naming: DateFormatter = {
            let formatter = DateFormatter()
            formatter.dateFormat = "yyyy-MM-dd'T'HH-mm-ss-SSS"
            formatter.timeZone = TimeZone(identifier: "UTC")
            formatter.locale = Locale(identifier: "en_US_POSIX")
            return formatter
        }()
    }
}
