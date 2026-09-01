import Foundation

/// A `UserDefaults` nobody else shares, and the name to read it back and tear it down. Never
/// `UserDefaults.standard`: it would change the installed app.
struct DefaultsSuite {
    let name: String
    let defaults: UserDefaults

    static func fresh(_ owner: String = #function) -> DefaultsSuite {
        let name = "\(owner)-\(UUID().uuidString)"
        return DefaultsSuite(name: name, defaults: UserDefaults(suiteName: name)!)
    }

    var stored: [String: Any] {
        UserDefaults.standard.persistentDomain(forName: name) ?? [:]
    }

    func remove() {
        UserDefaults.standard.removePersistentDomain(forName: name)
    }
}
