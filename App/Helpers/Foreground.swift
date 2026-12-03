import AppKit

extension NSApplication {
    /// Makes the app the active app, taking the foreground rather than asking for it. `activate()`
    /// competes on input recency and loses to System Settings; `ignoringOtherApps:` overrides that
    /// and is not deprecated in any shipping release. Do not "modernise" it to
    /// `NSRunningApplication`, whose equivalent option is deprecated and has no effect.
    func takeTheForeground() {
        activate(ignoringOtherApps: true)
    }

    /// Shows `controller`'s window with the app in the Dock and the app switcher, as a window of
    /// its own needs, taking the foreground for the reason `takeTheForeground()` gives.
    func show(_ controller: NSWindowController) {
        setActivationPolicy(.regular)
        controller.showWindow(nil)
        takeTheForeground()
    }

    /// Leaves the Dock and the app switcher once `closing` was the last of the app's windows: a
    /// menu bar app shows in them only while a window of its own is open.
    func returnToTheMenuBar(closing: NSWindow?) {
        let stillOpen = windows.contains {
            $0 !== closing && $0.isVisible && $0.styleMask.contains(.titled) && !($0 is NSPanel)
        }
        if !stillOpen { setActivationPolicy(.accessory) }
    }
}
