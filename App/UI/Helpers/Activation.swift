import AppKit
import SwiftUI

extension View {
    /// Runs when this view appears, and again whenever the app becomes active. For what the system
    /// owns and the app only reports: changing it means leaving for System Settings and coming
    /// back, so a value read once on appear would contradict the machine while the window is open.
    func onAppearOrActivate(_ perform: @escaping () -> Void) -> some View {
        onAppear(perform: perform)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                perform()
            }
    }
}

extension NSApplication {
    /// Makes the app the active app, taking the foreground rather than asking for it. `activate()`
    /// competes on input recency and loses to System Settings; `ignoringOtherApps:` overrides that
    /// and is not deprecated in any shipping release. Do not "modernise" it to
    /// `NSRunningApplication`, whose equivalent option is deprecated and has no effect.
    func takeTheForeground() {
        activate(ignoringOtherApps: true)
    }
}
