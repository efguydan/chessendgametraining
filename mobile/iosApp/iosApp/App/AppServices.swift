@preconcurrency import EndgameCore
import Foundation

/// What screens get from the shared code and from the device. Made once, when the app starts.
final class AppServices {
    let graph: any AppGraph
    let lastPositions: LastPositions
    let feedback: any FeedbackPlaying
    let feedbackSettings: FeedbackSettings
    let tipShop: any TipShop

    /// - Parameter storageDirectory: A folder of its own for tests and trial runs. Progress in it never reaches iCloud.
    init(
        engine: any PlatformEngine = StockfishAdapter(),
        feedback: (any FeedbackPlaying)? = nil,
        tipShop: any TipShop = StoreKitTipShop(),
        storageDirectory: URL? = nil,
        bundle: Bundle = .main
    ) throws {
        let endgames = try Self.positions("endgamedatabase", in: bundle)
        let matePuzzles = try Self.positions("checkmate", in: bundle)
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let userAgent = "ChessEndgamesTraining/\(version)"
        feedbackSettings = FeedbackSettings(defaults: storageDirectory == nil ? .standard : nil)
        self.feedback = feedback ?? Feedback(settings: feedbackSettings)
        self.tipShop = tipShop
        graph = if let storageDirectory {
            try createIosAppGraph(
                engine: engine, endgamesJson: endgames, matePuzzlesJson: matePuzzles, userAgent: userAgent,
                storageDirectory: storageDirectory.path(percentEncoded: false)
            )
        } else {
            try createIosAppGraph(
                engine: engine, endgamesJson: endgames, matePuzzlesJson: matePuzzles, userAgent: userAgent
            )
        }
        lastPositions = LastPositions(
            catalog: graph.positionCatalog, directory: storageDirectory ?? .applicationSupportDirectory
        )
    }

    private static func positions(_ name: String, in bundle: Bundle) throws -> String {
        guard let url = bundle.url(forResource: name, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
