import AppKit
import IOKit.hidsystem
import os
import Trackpads

/// The door out of the app on this Mac. Events go out in order on one queue, a key's each followed
/// by a pause: a receiving process needs a modifier's key-down to land before the key it modifies.
/// A button and the pointer go without one, or a drag would fall behind the hand.
struct HIDPosting: Posting {
    /// Told, on the main actor, of a launch that did not happen and why.
    let failed: @MainActor @Sendable (Action.Launch, String) -> Void

    func press(_ keyOrButton: KeyOrButton) {
        post(keyOrButton, isDown: true)
    }

    func release(_ keyOrButton: KeyOrButton) {
        post(keyOrButton, isDown: false)
    }

    /// A button's events carry the modifiers held as they go out, which a fresh event lacks, and
    /// it comes up where a drag left the pointer.
    private func post(_ keyOrButton: KeyOrButton, isDown: Bool) {
        Self.queue.async {
            var at = Self.pointer
            let isButton = if case .middleButton = keyOrButton { true } else { false }
            if isButton {
                at = isDown ? at : Self.tracked.pointer ?? at
                Self.tracked.pointer = isDown ? at : nil
                Self.tracked.unsent = .zero
            }
            let events = Self.events(
                for: keyOrButton, isDown: isDown, at: at, flags: Self.flagsHeld,
                from: CGEventSource(stateID: .hidSystemState))
            for event in events {
                event.post(tap: .cghidEventTap)
                if !isButton { Thread.sleep(forTimeInterval: Self.gap) }
            }
        }
    }

    /// From where the last drag put the pointer, which the window server may not have reached yet.
    func drag(_ keyOrButton: KeyOrButton, by delta: CGVector) {
        Self.queue.async {
            let from = Self.tracked.pointer ?? Self.pointer
            let to = Self.clamped(
                CGPoint(x: from.x + delta.dx, y: from.y + delta.dy), from: from, within: Self.displays)
            Self.tracked.pointer = to
            Self.dragEvent(
                holding: keyOrButton, to: to, delta: Self.whole(delta, unsent: &Self.tracked.unsent),
                flags: Self.flagsHeld, from: CGEventSource(stateID: .hidSystemState)
            )?.post(tap: .cghidEventTap)
        }
    }

    /// Counted against macOS's double-click interval, as the click it stands for would have been.
    func click() {
        let now = ProcessInfo.processInfo.systemUptime
        let interval = NSEvent.doubleClickInterval
        Self.queue.async {
            let count = Self.tracked.clicks.next(at: now, interval: interval)
            for event in Self.clickEvents(
                at: Self.pointer, count: count, flags: Self.flagsHeld,
                from: CGEventSource(stateID: .hidSystemState))
            {
                event.post(tap: .cghidEventTap)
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

    /// Not `private`, so tests can check each kind without posting. Only a button reads `location`
    /// and `flags`; a key states its own.
    nonisolated static func events(
        for keyOrButton: KeyOrButton, isDown: Bool, at location: CGPoint, flags: CGEventFlags,
        from source: CGEventSource?
    ) -> [CGEvent] {
        let events: [CGEvent?]
        switch keyOrButton {
        case let .keyCombination(combination):
            events = (isDown ? combination.pressing : combination.releasing)
                .map { event(for: $0, from: source) }
        case let .modifier(modifier):
            events = [event(for: isDown ? modifier.pressing : modifier.releasing, from: source)]
        // Media keys are system-defined events with no keycode.
        case let .mediaKey(key):
            let state = Int(isDown ? NX_KEYDOWN : NX_KEYUP)
            events = [NSEvent.otherEvent(
                with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0,
                windowNumber: 0, context: nil, subtype: Int16(NX_SUBTYPE_AUX_CONTROL_BUTTONS),
                data1: Int(key.keyType) << 16 | state << 8, data2: -1)?.cgEvent]
        case .middleButton:
            events = [middleButton(
                isDown ? .otherMouseDown : .otherMouseUp, at: location, flags: flags, from: source)]
        }
        return events.compactMap { $0 }.map(marked)
    }

    /// The pointer moved to `location`, `delta` whole points from the last event, with the button
    /// held. Nil for a key, which no drag holds.
    nonisolated static func dragEvent(
        holding keyOrButton: KeyOrButton, to location: CGPoint, delta: (x: Int64, y: Int64),
        flags: CGEventFlags, from source: CGEventSource?
    ) -> CGEvent? {
        guard case .middleButton = keyOrButton,
            let event = middleButton(.otherMouseDragged, at: location, flags: flags, from: source)
        else { return nil }
        event.setIntegerValueField(.mouseEventDeltaX, value: delta.x)
        event.setIntegerValueField(.mouseEventDeltaY, value: delta.y)
        return marked(event)
    }

    /// The whole points of `delta` and what `unsent` held over, keeping the fraction for the next.
    nonisolated static func whole(_ delta: CGVector, unsent: inout CGVector) -> (x: Int64, y: Int64) {
        let total = CGVector(dx: delta.dx + unsent.dx, dy: delta.dy + unsent.dy)
        let whole = CGVector(dx: total.dx.rounded(.towardZero), dy: total.dy.rounded(.towardZero))
        unsent = CGVector(dx: total.dx - whole.dx, dy: total.dy - whole.dy)
        return (Int64(whole.dx), Int64(whole.dy))
    }

    /// The ordinary button down and up at `location`, as click number `count` of a run.
    nonisolated static func clickEvents(
        at location: CGPoint, count: Int, flags: CGEventFlags, from source: CGEventSource?
    ) -> [CGEvent] {
        [CGEventType.leftMouseDown, .leftMouseUp].compactMap { type in
            let event = CGEvent(
                mouseEventSource: source, mouseType: type, mouseCursorPosition: location,
                mouseButton: .left)
            event?.setIntegerValueField(.mouseEventClickState, value: Int64(count))
            event?.flags = flags
            return event.map(marked)
        }
    }

    /// Button 2 is stated twice, as button and as number: a receiver reads the number.
    nonisolated private static func middleButton(
        _ type: CGEventType, at location: CGPoint, flags: CGEventFlags, from source: CGEventSource?
    ) -> CGEvent? {
        let event = CGEvent(
            mouseEventSource: source, mouseType: type, mouseCursorPosition: location,
            mouseButton: .center)
        event?.setIntegerValueField(.mouseEventButtonNumber, value: 2)
        event?.flags = flags
        return event
    }

    nonisolated private static func marked(_ event: CGEvent) -> CGEvent {
        event.markPostedByTheApp()
        return event
    }

    /// `point`, or where it leaves the display `from` is on: a pointer off every display would go
    /// on moving where nothing shows it.
    nonisolated static func clamped(
        _ point: CGPoint, from: CGPoint, within displays: [CGRect]
    ) -> CGPoint {
        guard !displays.contains(where: { $0.contains(point) }),
            let display = displays.first(where: { $0.contains(from) }) ?? displays.first
        else { return point }
        return CGPoint(
            x: min(max(point.x, display.minX), display.maxX - 1),
            y: min(max(point.y, display.minY), display.maxY - 1))
    }

    /// Which click of a run a click is: the next, inside the double-click interval of the last.
    struct ClickCount {
        private var last: (at: TimeInterval, count: Int)?

        mutating func next(at now: TimeInterval, interval: TimeInterval) -> Int {
            let count = last.map { now - $0.at <= interval ? $0.count + 1 : 1 } ?? 1
            last = (now, count)
            return count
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

    /// What posting keeps between events, read and written only on `queue`.
    private final class Tracked: @unchecked Sendable {
        /// Where a held button has taken the pointer.
        var pointer: CGPoint?
        /// The fraction of a point the drag has moved and no event has carried yet.
        var unsent = CGVector.zero
        var clicks = ClickCount()
    }

    nonisolated private static let tracked = Tracked()

    nonisolated private static var pointer: CGPoint { CGEvent(source: nil)?.location ?? .zero }

    nonisolated private static var flagsHeld: CGEventFlags {
        CGEventSource.flagsState(.combinedSessionState)
    }

    nonisolated private static var displays: [CGRect] {
        var count: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &count)
        var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
        CGGetActiveDisplayList(count, &ids, &count)
        return ids.prefix(Int(count)).map(CGDisplayBounds)
    }

    nonisolated private static let log = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "unbundled", category: "launch")
}
