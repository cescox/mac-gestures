import Foundation

extension Bundle {
    /// The version a person sees, as the build wrote it from `MARKETING_VERSION`.
    var version: String {
        object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }
}
