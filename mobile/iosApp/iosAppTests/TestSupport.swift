@testable import Endgames
@preconcurrency import EndgameCore
import Foundation
import Testing

/// Answers with the moves a test has lined up, and otherwise lets the shared code wait.
nonisolated final class ScriptedEngine: PlatformEngine, @unchecked Sendable {
    struct Search {
        let fen: String
        let moves: [String]
        let completion: SearchCompletion
        let handle: Handle
    }

    final class Handle: SearchHandle, @unchecked Sendable {
        private(set) var isCancelled = false
        func cancel() { isCancelled = true }
    }

    private(set) var searches: [Search] = []
    var replies: [String] = []
    var fails = false

    /// Starts over for another game in the same test.
    func reset() {
        searches = []
        replies = []
    }

    func search(
        fen: String, moves: [String], depth: Int32, milliseconds: Int32, completion: SearchCompletion
    ) -> any SearchHandle {
        let search = Search(fen: fen, moves: moves, completion: completion, handle: Handle())
        searches.append(search)
        if fails {
            DispatchQueue.global().async { completion.failed() }
        } else if !replies.isEmpty {
            let reply = replies.removeFirst()
            DispatchQueue.global().async { completion.found(move: reply) }
        }
        return search.handle
    }
}

final class RecordingFeedback: FeedbackPlaying {
    private(set) var cues: [FeedbackCue] = []
    private(set) var announcements: [String] = []

    func play(_ cue: FeedbackCue) { cues.append(cue) }
    func announce(_ text: String) { announcements.append(text) }
}

extension AppServices {
    /// Services with their own empty storage and no network.
    static func forTesting(
        engine: any PlatformEngine, feedback: any FeedbackPlaying = RecordingFeedback(), movesToMate: Bool = false,
        searchSeconds: Int32 = 10, searchDepth: Int32 = 20
    ) throws -> AppServices {
        let services = try AppServices(
            engine: engine, feedback: feedback, tipShop: FakeTipShop(),
            storageDirectory: .temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory),
            bundle: Bundle(for: AppServices.self)
        )
        services.graph.settingsRepository.setPractice(PracticeSettings(
            useTablebase: false, countsRepetition: true, searchDepth: searchDepth, searchSeconds: searchSeconds,
            trivialPositions: .ask, showsMovesToMate: movesToMate, allowsPremoves: true
        ))
        return services
    }
}

/// Waits for something that arrives through the shared code's own tasks. It ends as soon as that is there, so the limit
/// only matters when a test fails. It is generous, because GitHub's machines can be very slow.
func eventually(
    _ what: Comment, within limit: Duration = .seconds(60), sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: () -> Bool
) async throws {
    let deadline = ContinuousClock.now + limit
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record(what, sourceLocation: sourceLocation)
            throw CancellationError()
        }
        try await Task.sleep(for: .milliseconds(10))
    }
}

extension Square {
    convenience init(_ name: String) {
        let characters = Array(name.utf8)
        self.init(file: Int32(characters[0]) - 97, rank: Int32(characters[1]) - 49)
    }
}
