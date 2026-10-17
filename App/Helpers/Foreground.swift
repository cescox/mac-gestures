import AppKit

extension NSApplication {
    /// Makes the app the active app, taking the foreground rather than asking for it. `activate()`
    /// competes on input recency and loses to System Settings; `ignoringOtherApps:` overrides that
    /// and is not deprecated in any shipping release. Do not "modernise" it to
    /// `NSRunningApplication`, whose equivalent option is deprecated and has no effect.
    func takeTheForeground() {
        activate(ignoringOtherApps: true)
    }
}
