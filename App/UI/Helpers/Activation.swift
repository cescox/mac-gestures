import AppKit
import SwiftUI

extension View {
    /// Runs when this view appears, and again whenever the app becomes active. For what the system
    /// owns and this app only reports: changing it means leaving and coming back, so a value read
    /// once would contradict the machine for as long as the window stays open.
    func onAppearOrActivate(_ perform: @escaping () -> Void) -> some View {
        onAppear(perform: perform)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                perform()
            }
    }
}
