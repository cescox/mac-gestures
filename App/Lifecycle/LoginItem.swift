import ServiceManagement

/// Whether the app starts itself at login, and the one place that is asked or set.
enum LoginItem {
    /// Whether macOS will start the app at the next login. Asked, never remembered: Login Items can
    /// change it while the app is not running.
    static var isRegistered: Bool { SMAppService.mainApp.status == .enabled }

    /// Registers or unregisters, and answers what the system says afterwards, since registration
    /// can fail and a switch showing a state nobody reached would be a lie.
    @discardableResult
    static func setRegistered(_ wanted: Bool) -> Bool {
        try? (wanted ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister())
        return isRegistered
    }
}
