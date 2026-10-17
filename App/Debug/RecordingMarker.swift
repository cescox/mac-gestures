import AppKit
import Recordings

/// Marks the recording when Control and Shift are tapped together, from anywhere, for as long as it
/// lives. Debug builds only.
///
/// Modifiers alone type nothing in the app in front, and Shift alone is pressed by every capital
/// letter. The mark is made once both are up; Option or Command joining in calls it off. Two
/// monitors: a global one hears only keys sent to other apps, so the app's own window needs the
/// local one.
@MainActor
final class RecordingMarker {
    /// Installed for this marker's life and taken out with it.
    private let monitors: [Any]

    init(marking recording: Recording?) {
        var bothHeld = false
        let watch: (NSEvent) -> Void = { event in
            let held = event.modifierFlags.intersection([.control, .shift, .option, .command])
            if held == [.control, .shift] {
                bothHeld = true
            } else if !held.isSubset(of: [.control, .shift]) {
                bothHeld = false
            } else if held.isEmpty, bothHeld {
                bothHeld = false
                recording?.mark()
            }
        }
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged, handler: watch),
            NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { watch($0); return $0 },
        ].compactMap { $0 }
    }

    isolated deinit {
        for monitor in monitors { NSEvent.removeMonitor(monitor) }
    }
}
