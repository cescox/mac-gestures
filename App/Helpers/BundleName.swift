import Foundation

extension Bundle {
    /// The product's name, as the build wrote it into the bundle from `APP_NAME`. Everything that
    /// shows the name reads it here.
    var name: String {
        object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundleURL.deletingPathExtension().lastPathComponent
    }
}
