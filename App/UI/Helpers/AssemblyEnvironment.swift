import SwiftUI

extension View {
    /// Puts every app object a hosted view reads into its environment, which a hosting controller
    /// does not inherit. One list, for each window the app opens.
    func environment(_ assembly: Assembly) -> some View {
        environment(assembly.listening)
            .environment(assembly.permission)
            .environment(assembly.trackpadMonitor)
            .environment(assembly.gestureHistory)
            .environment(assembly.settingsStore)
            .environment(assembly.boundActions)
            .environment(assembly.systemOptions)
            .environment(assembly.scrollZoom)
            .environment(assembly.updates)
            .environment(\.debugTools, assembly.debugTools)
    }
}
