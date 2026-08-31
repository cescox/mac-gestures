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
