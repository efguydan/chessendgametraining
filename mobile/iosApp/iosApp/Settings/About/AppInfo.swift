import Foundation

enum AppInfo {
    static let name = "Chess Endgames Training"
    static let source = URL(string: "https://github.com/efguydan/chessendgametraining")!
    static let issues = source.appending(path: "issues")
    /// The app that this one is based on.
    static let original = URL(string: "https://github.com/supertorpe/chessendgametraining")!
    /// The number App Store Connect gives the app, such as "1234567890". Empty until there is one, and then the app
    /// does not ask for a rating.
    static let appStoreID = ""

    /// The App Store's page to write a review on. `nil` without an app there.
    static func reviewPage(appStoreID: String = appStoreID) -> URL? {
        appStoreID.isEmpty ? nil : URL(string: "https://apps.apple.com/app/id\(appStoreID)?action=write-review")
    }

    /// Such as "Version 0.0.1 (1)".
    static func version(in bundle: Bundle = .main) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "Version \(version) (\(build))"
    }
}
