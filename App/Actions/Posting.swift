import os
import AppKit

/// The only code that reaches out of the app and does something to the rest of the Mac.
///
/// Off the main thread, each event followed by a pause: the receiver needs a modifier's key-down
/// to land before the key it modifies arrives.
enum Posting {
    static func perform(_ action: Action) {
        switch action {
        case let .keyCombination(combination): post(combination.keystrokes)
        case let .modifier(modifier): post(modifier.keystrokes)
        case let .mediaKey(mediaKey): postMediaKey(mediaKey)
        case .middleClick: clickMiddle()
        case let .runShortcut(name): runShortcut(named: name)
        case let .openApp(url): open(url)
        case let .openURL(url): open(url)
        }
    }

    private static func post(_ keystrokes: [Keystroke]) {
        queue.async {
            let source = CGEventSource(stateID: .hidSystemState)
            for keystroke in keystrokes {
                guard let event = CGEvent(
                    keyboardEventSource: source, virtualKey: keystroke.key, keyDown: keystroke.isDown)
                else { continue }
                event.flags = keystroke.flags
                event.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: gap)
            }
        }
    }

    /// System-defined events with an NX type payload and the pressed bit packed in; there is no
    /// keycode.
    private static func postMediaKey(_ mediaKey: Action.MediaKey) {
        queue.async {
            for isDown in [true, false] {
                let state = isDown ? 0x0A : 0x0B
                guard let event = NSEvent.otherEvent(
                    with: .systemDefined, location: .zero, modifierFlags: [], timestamp: 0,
                    windowNumber: 0, context: nil, subtype: 8,
                    data1: Int(mediaKey.type) << 16 | state << 8, data2: -1)
                else { continue }
                event.cgEvent?.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: gap)
            }
        }
    }

    /// Button 2 is stated twice, as the event's button and its number: `otherMouseDown` carries no
    /// button of its own and a receiver reads the number.
    private static func clickMiddle() {
        queue.async {
            let location = CGEvent(source: nil)?.location ?? .zero
            let source = CGEventSource(stateID: .hidSystemState)
            for type in [CGEventType.otherMouseDown, .otherMouseUp] {
                guard let event = CGEvent(
                    mouseEventSource: source, mouseType: type,
                    mouseCursorPosition: location, mouseButton: .center)
                else { continue }
                event.setIntegerValueField(.mouseEventButtonNumber, value: 2)
                event.post(tap: .cghidEventTap)
                Thread.sleep(forTimeInterval: gap)
            }
        }
    }

    /// An app or web address, in whatever opens it. Needs no bookmark or entitlement: launching by
    /// URL works inside the sandbox with nothing declared.
    private static func open(_ url: URL) {
        if url.isFileURL {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    /// One of the person's own Shortcuts, run by a child process. `/usr/bin/shortcuts` inherits the
    /// sandbox yet reaches the Shortcuts daemon with no entitlement or prompt, unlike Apple Events.
    private static func runShortcut(named name: String) {
        queue.async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: shortcuts)
            process.arguments = ["run", name]
            try? process.run()
        }
    }

    /// The names in the person's own library, or nil where it could not be read: read as empty, it
    /// would grey *Run Shortcut…* and call every bound Shortcut missing.
    static func shortcutNames() -> [String]? {
        names(from: shortcuts, arguments: ["list"], timeout: readTimeout)
    }

    /// The lines a command prints, or nil if it cannot run, fails, or outlasts `timeout` seconds. A
    /// command still going then is stopped, so a `shortcuts` that never answers cannot hang the
    /// sheet.
    static func names(from executable: String, arguments: [String], timeout: TimeInterval) -> [String]? {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        guard (try? process.run()) != nil else { return nil }
        let timedOut = OSAllocatedUnfairLock(initialState: false)
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
            guard process.isRunning else { return }
            timedOut.withLock { $0 = true }
            process.terminate()
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, !timedOut.withLock({ $0 }) else { return nil }

        return String(decoding: data, as: UTF8.self)
            .split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    /// Past any listing time, short of a wait anybody would sit through.
    private static let readTimeout: TimeInterval = 10

    private static let shortcuts = "/usr/bin/shortcuts"

    /// How long each event is given to land before the next one is sent.
    private static let gap: TimeInterval = 0.01

    /// Serial, so two gestures firing close together cannot interleave their events.
    private static let queue = DispatchQueue(label: "posting")
}
