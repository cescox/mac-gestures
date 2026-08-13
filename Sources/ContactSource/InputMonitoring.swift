import CoreGraphics

/// The permission a listen-only event tap needs, the only tier a sandboxed App Store app can hold.
public enum InputMonitoring {
    /// Whether the permission was held when this process started. The answer is cached at launch,
    /// so an app granted while running is told "denied" for as long as it lives; anything later
    /// has to test the permission by creating a tap.
    public static var isGranted: Bool { CGPreflightListenEventAccess() }

    /// Asks for the permission, showing the system prompt the first time. Left alone, the prompt
    /// appears only when a tap is created, and a refused tap looks like a broken app.
    @discardableResult
    public static func request() -> Bool { CGRequestListenEventAccess() }
}
