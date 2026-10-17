import AppKit
import IOKit.hidsystem
import os

/// The door out of the app on this Mac. Events go out on a queue, each followed by a pause: a
/// receiving process needs a modifier's key-down to land before the key it modifies.
struct HIDPosting: Posting {
    /// Told, on the main actor, of a launch that did not happen and why.
    let failed: @MainActor @Sendable (Action.Launch, String) -> Void

    func press(_ keyOrButton: KeyOrButton) {
        post(keyOrButton, isDown: true)
    }

    func release(_ keyOrButton: KeyOrButton) {
        post(keyOrButton, isDown: false)
    }

    private func post(_ keyOrButton: KeyOrButton, isDown: Bool) {
        Self.queue.async {
            let source = CGEventSource(stateID: .hidSystemState)
            for event in Self.events(for: keyOrButton, isDown: isDown, from: source) {
                event.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: Self.gap)
            }
        }
    }

    func openApp(at url: URL) {
        let failed = failed
        // Launch Services alerts for an app that is gone, so a missing one is reported here
        // instead.
        guard Action.Launch.appExists(at: url) else {
            Self.report(.app(url), CocoaError(.fileNoSuchFile).localizedDescription, to: failed)
            return
        }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) {
            _, error in
            if let error { Self.report(.app(url), error.localizedDescription, to: failed) }
        }
    }

    /// Asynchronous: finding what opens an address can take as long as Launch Services likes.
    func open(_ url: URL) {
        let failed = failed
        NSWorkspace.shared.open(url, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            if let error { Self.report(.webAddress(url), error.localizedDescription, to: failed) }
        }
    }

    /// Through the command-line tool: Apple Events would need an entitlement that risks App Store
    /// review.
    func runShortcut(named name: String) {
        let failed = failed
        Self.queue.async {
            Self.run(ShortcutsLibrary.executable, arguments: ["run", name]) { reason in
                Self.report(.shortcut(name: name), reason, to: failed)
            }
        }
    }

    /// Starts a command and tells `failed` why if it cannot start or ends in an error. Never waits:
    /// a Shortcut runs as long as it likes. Standard error is drained as it arrives, or a full pipe
    /// stalls the command.
    nonisolated static func run(
        _ executable: String, arguments: [String],
        failed: @escaping @Sendable (String) -> Void
    ) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let errors = Pipe()
        process.standardError = errors
        let said = OSAllocatedUnfairLock(initialState: Data())
        let allSaid = DispatchGroup()
        allSaid.enter()
        process.terminationHandler = { process in
            // Waits for stderr's end as well: exit can arrive before the last chunk is read.
            allSaid.notify(queue: .global()) {
                let status = process.terminationStatus
                let line = String(decoding: said.withLock { $0 }, as: UTF8.self)
                    .split(whereSeparator: \.isNewline).last.map { ": \($0)" } ?? ""
                switch process.terminationReason {
                case .exit where status != 0: failed("exited with status \(status)\(line)")
                case .uncaughtSignal: failed("stopped by signal \(status)\(line)")
                default: return
                }
            }
        }
        do {
            try process.run()
        } catch {
            failed(error.localizedDescription)
            return
        }
        // An empty read is the end of the output; the handler must be cleared or it fires for ever.
        errors.fileHandleForReading.readabilityHandler = { handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else {
                handle.readabilityHandler = nil
                allSaid.leave()
                return
            }
            said.withLock { $0 = lastLine(of: $0 + chunk) }
        }
    }

    nonisolated private static func lastLine(of output: Data) -> Data {
        let isNewline = { (byte: UInt8) in
            byte == UInt8(ascii: "\n") || byte == UInt8(ascii: "\r")
        }
        guard let end = output.lastIndex(where: { !isNewline($0) }),
            let start = output[..<end].lastIndex(where: isNewline)
        else { return output }
        return Data(output[(start + 1)...])
    }

    /// Public reason, private subject: what was launched is the person's.
    nonisolated private static func report(
        _ launch: Action.Launch, _ reason: String,
        to failed: @escaping @MainActor @Sendable (Action.Launch, String) -> Void
    ) {
        log.error("\(String(describing: launch), privacy: .private) failed: \(reason, privacy: .public)")
        Task { @MainActor in failed(launch, reason) }
    }

    /// Not `private`, so tests can check each kind without posting.
    nonisolated static func events(
        for keyOrButton: KeyOrButton, isDown: Bool, from source: CGEventSource?
    ) -> [CGEvent] {
        switch keyOrButton {
        case let .keyCombination(combination):
            return (isDown ? combination.pressing : combination.releasing)
                .compactMap { event(for: $0, from: source) }
        case let .modifier(modifier):
            return [event(for: isDown ? modifier.pressing : modifier.releasing, from: source)]
                .compactMap { $0 }
        // Media keys are system-defined events with no keycode.
        case let .mediaKey(key):
            let state = Int(isDown ? NX_KEYDOWN : NX_KEYUP)
            let event = NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: 0, context: nil, subtype: Int16(NX_SUBTYPE_AUX_CONTROL_BUTTONS),
                data1: Int(key.keyType) << 16 | state << 8, data2: -1)?.cgEvent
            return [event].compactMap { $0 }
        // Button 2 is stated twice, as button and as number: a receiver reads the number.
        case .middleButton:
            let event = CGEvent(
                mouseEventSource: source, mouseType: isDown ? .otherMouseDown : .otherMouseUp,
                mouseCursorPosition: CGEvent(source: nil)?.location ?? .zero, mouseButton: .center)
            event?.setIntegerValueField(.mouseEventButtonNumber, value: 2)
            return [event].compactMap { $0 }
        }
    }

    nonisolated private static func event(
        for keystroke: Keystroke, from source: CGEventSource?
    ) -> CGEvent? {
        let event = CGEvent(
            keyboardEventSource: source, virtualKey: keystroke.key, keyDown: keystroke.isDown)
        event?.flags = keystroke.flags
        return event
    }

    nonisolated private static let gap: TimeInterval = 0.01

    /// Serial, so two gestures cannot interleave their events.
    private static let queue = DispatchQueue(label: "posting")

    nonisolated private static let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "unbundled", category: "launch")
}
