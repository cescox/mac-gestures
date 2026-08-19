import CoreGraphics

/// The permission a listen-only event tap needs, the only tier a sandboxed App Store app can hold.
public enum InputMonitoring {
    /// Whether the permission is held, honest only until `request` has been called: the answer is
    /// then frozen for the process, and asking is the app's first act. Anything after launch has
    /// to test the permission by creating a tap.
    public static var isGranted: Bool { CGPreflightListenEventAccess() }

    /// Asks for the permission, showing the system prompt the first time. Left alone, the prompt
    /// appears only when a tap is created, and a refused tap looks like a broken app.
    @discardableResult
    public static func request() -> Bool { CGRequestListenEventAccess() }
}
