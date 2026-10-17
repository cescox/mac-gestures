import CoreGraphics
import Foundation

/// One `CGEventTap` in the main run loop, for as long as this object lives.
///
/// The callback holds an unretained pointer to this, so `deinit` must remove the source, or the
/// system calls into freed memory.
///
/// macOS disables a tap whose callback is slow, or on certain user input, and never re-enables it;
/// a dead tap reads exactly like an untouched trackpad. So this re-enables itself and tells its
/// owner that events went past unseen.
@MainActor
final class EventTap {
    private var port: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    private let reenabled: @MainActor () -> Void
    private let drops: @MainActor (CGEvent) -> Bool

    /// Whether the window server delivers to this tap. Off, no event waits on its answer, and it
    /// keeps its permission, so switching on cannot fail.
    var isEnabled = true {
        didSet {
            guard isEnabled != oldValue, let port else { return }
            CGEvent.tapEnable(tap: port, enable: isEnabled)
        }
    }

    /// Installs the tap, or fails. Without the permission a listen-only tap is still created but
    /// sees only this app's own window; a filtering tap is refused.
    ///
    /// `drops` returning true takes the event out of the stream, for a filtering tap only.
    /// `reenabled` is called once macOS's disabling has been undone.
    init?(
        _ options: CGEventTapOptions,
        over mask: CGEventMask,
        reenabled: @escaping @MainActor () -> Void,
        drops: @escaping @MainActor (CGEvent) -> Bool
    ) {
        self.reenabled = reenabled
        self.drops = drops

        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: options,
            eventsOfInterest: mask,
            callback: { _, type, event, context in
                guard let context else { return Unmanaged.passUnretained(event) }
                // The source is added to the main run loop, so this is on the main thread.
                let dropped = MainActor.assumeIsolated {
                    Unmanaged<EventTap>.fromOpaque(context).takeUnretainedValue().handle(type, event)
                }
                return dropped ? nil : Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return nil }

        self.port = port
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    /// The mask for `types`. Generic because AppKit's gesture events have no `CGEventType` case.
    nonisolated static func mask<EventType: RawRepresentable>(
        of types: [EventType]
    ) -> CGEventMask where EventType.RawValue: BinaryInteger {
        types.reduce(0) { $0 | (1 as CGEventMask) << CGEventMask($1.rawValue) }
    }

    isolated deinit {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        if let port { CFMachPortInvalidate(port) }
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // The notice can arrive for a tap the owner has just switched off.
            guard isEnabled, let port else { return false }
            CGEvent.tapEnable(tap: port, enable: true)
            reenabled()
            return false
        default:
            return drops(event)
        }
    }
}
