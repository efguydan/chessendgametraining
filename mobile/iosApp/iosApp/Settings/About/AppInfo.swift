import Foundation

enum AppInfo {
    static let name = "Chess Endgames Training"
    static let source = URL(string: "https://github.com/efguydan/chessendgametraining")!
    static let issues = source.appending(path: "issues")

    /// Such as "Version 1.0 (1)".
    static func version(in bundle: Bundle = .main) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        return "Version \(version) (\(build))"
    }
}
