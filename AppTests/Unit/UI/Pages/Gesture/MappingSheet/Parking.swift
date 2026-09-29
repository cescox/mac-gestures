import AppKit

extension NSWindow {
    /// A window holding `view` that is never shown. Whether there is a window, and who is first
    /// responder in it, is answered the same by a titled window and a borderless one.
    static func parking(_ view: NSView) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 240, height: 100),
            styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView?.addSubview(view)
        return window
    }
}
