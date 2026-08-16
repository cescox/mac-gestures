import Foundation
import Frames

public extension Recording {
    /// Writes a recording as it happens.
    ///
    /// Frames are appended the moment they arrive, so an interrupted run keeps everything it had.
    /// The declaration is written last, because nothing in it is true until the run stops.
    final class Writer {
        private let handle: FileHandle
        private var trackpads: [TrackpadNumber: Size] = [:]
        private var first: TimeInterval?
        private var last: TimeInterval?

        /// Nil when the file cannot be created, the only failure worth a caller's attention.
        public init?(at url: URL) {
            FileManager.default.createFile(atPath: url.path(percentEncoded: false), contents: nil)
            guard let handle = try? FileHandle(forWritingTo: url) else { return nil }
            self.handle = handle
        }

        /// Onto the end of a file that already has its frames: a cut copies lines, then declares
        /// itself.
        public init?(appendingTo url: URL) {
            guard let handle = try? FileHandle(forWritingTo: url) else { return nil }
            try? handle.seekToEnd()
            self.handle = handle
        }

        public func write(_ frame: Frame) {
            trackpads[frame.trackpad] = frame.size
            if first == nil { first = frame.time }
            last = frame.time

            guard var data = try? Format.data(of: Format.Written(frame)) else { return }
            data.append(0x0A)
            handle.write(data)
        }

        /// Declares what the machine can attest and the caller's claims, then closes the file.
        ///
        /// Claims are a parameter, not a default, so no caller can declare without deciding them.
        @discardableResult
        public func finish(note: String, claims: [Claim]) -> Declaration {
            let declaration = Declaration(
                recorded: Date(),
                machine: Self.machine,
                trackpads: trackpads
                    .sorted { $0.key.value < $1.key.value }
                    .map { Declaration.Trackpad(number: $0.key, size: $0.value) },
                seconds: (last ?? 0) - (first ?? 0),
                note: note,
                claims: claims
            )
            declare(declaration)
            return declaration
        }

        /// Writes a declaration made elsewhere, and closes the file: a cut's lines this writer
        /// never saw.
        public func declare(_ declaration: Declaration) {
            if var data = try? Format.data(of: Format.Declared(declaration)) {
                data.append(0x0A)
                handle.write(data)
            }
            try? handle.close()
        }

        /// The model and the system version. Nothing that names a person: a host name is
        /// somebody's.
        private static var machine: String {
            var length = 0
            sysctlbyname("hw.model", nil, &length, nil, 0)
            var model = [UInt8](repeating: 0, count: length)
            sysctlbyname("hw.model", &model, &length, nil, 0)

            let version = ProcessInfo.processInfo.operatingSystemVersion
            return "\(String(decoding: model.prefix(while: { $0 != 0 }), as: UTF8.self)), macOS \(version.majorVersion).\(version.minorVersion).\(version.patchVersion)"
        }
    }
}
