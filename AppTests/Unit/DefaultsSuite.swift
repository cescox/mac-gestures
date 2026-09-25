import Foundation

/// A `UserDefaults` nobody else shares, and the name to read it back and tear it down. Never
/// `UserDefaults.standard`: it would change the installed app. The name is a path in a folder of
/// its own, which can be removed for good where a preferences file cannot.
struct DefaultsSuite {
    let name: String
    let defaults: UserDefaults

    static func fresh(_ owner: String = #function) -> DefaultsSuite {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "\(owner)-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = folder.appending(path: "defaults").path
        return DefaultsSuite(name: name, defaults: UserDefaults(suiteName: name)!)
    }

    var stored: [String: Any] {
        UserDefaults.standard.persistentDomain(forName: name) ?? [:]
    }

    func remove() {
        UserDefaults.standard.removePersistentDomain(forName: name)
        // The emptied domain is written back later, and only a missing folder turns it away.
        let folder = URL(fileURLWithPath: name).deletingLastPathComponent()
        try? FileManager.default.removeItem(at: folder)
    }
}
