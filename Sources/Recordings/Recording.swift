import Foundation

/// Everything the raw touch stream has said lately, kept on disk so a failure noticed at any point
/// in a day can be looked at afterwards. Nothing in the product reads it; a person does. A
/// directory of files rather than one, because a cap can only take a whole file.
public struct Recording: Sendable {
    public let directory: URL
    public let retention: Retention

    public init(in directory: URL, retention: Retention = Retention()) {
        self.directory = directory
        self.retention = retention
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

    public func bytes() -> Int {
        files().reduce(0) { $0 + $1.bytes }
    }

    /// Deletes whatever the retention no longer covers: too old first, then oldest-first until
    /// inside the size cap. `open` is the file being written to and is never deleted, though it
    /// still counts.
    func prune(keeping open: URL? = nil) {
        // By name, never by `URL`: two URLs naming one file need not be equal, and the file missed
        // would be the open one.
        let held = open?.lastPathComponent
        var kept: [File] = []
        let oldest = Date(timeIntervalSinceNow: -Double(retention.days) * 24 * 60 * 60)
        for file in files() {
            if file.url.lastPathComponent != held, file.opened < oldest {
                try? FileManager.default.removeItem(at: file.url)
            } else {
                kept.append(file)
            }
        }

        var total = kept.reduce(0) { $0 + $1.bytes }
        for file in kept where total > retention.bytes {
            guard file.url.lastPathComponent != held else { continue }
            try? FileManager.default.removeItem(at: file.url)
            total -= file.bytes
        }
    }

    /// Deletes everything. Internal: the writer closes the file it holds first, via
    /// `Recording.Writer.purge`.
    func purge() {
        for file in files() { try? FileManager.default.removeItem(at: file.url) }
    }

    struct File {
        let url: URL
        let opened: Date
        let bytes: Int
    }

    /// Every file in the recording, oldest first.
    func files() -> [File] {
        let found = (try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.fileSizeKey]
        )) ?? []
        return found
            .filter { $0.pathExtension == Self.fileExtension }
            .compactMap { url in
                guard let opened = Self.opened(from: url) else { return nil }
                let values = try? url.resourceValues(forKeys: [.fileSizeKey])
                return File(url: url, opened: opened, bytes: values?.fileSize ?? 0)
            }
            .sorted { $0.url.lastPathComponent < $1.url.lastPathComponent }
    }

    private static let fileExtension = "jsonl"

    /// Named for the moment it was opened, spelled so that sorting the names sorts the files.
    /// Dashes, not colons: Finder shows a colon as a slash.
    static func name(openedAt opened: Date) -> String {
        "\(naming.string(from: opened)).\(fileExtension)"
    }

    static func opened(from url: URL) -> Date? {
        naming.date(from: url.deletingPathExtension().lastPathComponent)
    }

    /// UTC and a fixed locale, so a name means the same thing, and sorts the same, wherever it is
    /// read.
    private static let naming: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd'T'HH-mm-ss-SSS"
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()
}
