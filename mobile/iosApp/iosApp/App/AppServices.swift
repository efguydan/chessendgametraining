@preconcurrency import EndgameCore
import Foundation

/// What screens get from the shared code and from the device. Made once, when the app starts.
final class AppServices {
    let graph: any AppGraph
    let lastPositions: LastPositions
    let feedback: any FeedbackPlaying
    let feedbackSettings: FeedbackSettings
    /// What to play by itself, in a trial run.
    let rehearsal: Rehearsal?

    /// - Parameters:
    ///   - storageDirectory: A folder of its own for tests and trial runs. Progress in it never reaches iCloud.
    ///   - rehearsal: Moves to play by itself. The engine then replies as they say.
    init(
        engine: any PlatformEngine = StockfishAdapter(),
        feedback: (any FeedbackPlaying)? = nil,
        storageDirectory: URL? = nil,
        rehearsal: Rehearsal? = nil,
        bundle: Bundle = .main
    ) throws {
        let engine = rehearsal?.opponent(otherwise: engine) ?? engine
        self.rehearsal = rehearsal
        let endgames = try Self.json("endgamedatabase", in: bundle)
        let matePuzzles = try Self.json("checkmate", in: bundle)
        let composers = try Self.json("composers", in: bundle)
        let corrections = try Self.json("corrections", in: bundle)
        let lessons = try Self.json("lessons", in: bundle)
        let approaches = try Self.json("approaches", in: bundle)
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let userAgent = "ChessEndgamesTraining/\(version)"
        feedbackSettings = FeedbackSettings(defaults: storageDirectory == nil ? .standard : nil)
        self.feedback = feedback ?? Feedback(settings: feedbackSettings)
        graph = if let storageDirectory {
            try createIosAppGraph(
                engine: engine, endgamesJson: endgames, matePuzzlesJson: matePuzzles,
                composersJson: composers, correctionsJson: corrections, lessonsJson: lessons,
                approachesJson: approaches, userAgent: userAgent,
                storageDirectory: storageDirectory.path(percentEncoded: false)
            )
        } else {
            try createIosAppGraph(
                engine: engine, endgamesJson: endgames, matePuzzlesJson: matePuzzles,
                composersJson: composers, correctionsJson: corrections, lessonsJson: lessons,
                approachesJson: approaches, userAgent: userAgent
            )
        }
        lastPositions = LastPositions(
            catalog: graph.positionCatalog, directory: storageDirectory ?? .applicationSupportDirectory
        )
    }

    private static func json(_ name: String, in bundle: Bundle) throws -> String {
        guard let url = bundle.url(forResource: name, withExtension: "json") else { throw CocoaError(.fileNoSuchFile) }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
