import CStockfish
import Foundation
import StockfishKit
import Testing

@Suite(.serialized) struct StockfishEngineTests {
    private static let engine = try! StockfishEngine()
    private let queenEnding = "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1"
    private let longSearch = "4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 w - - 0 1"

    @Test func findsMateAndReportsItFromTheMoversSide() async throws {
        let winning = try await Self.engine.search(fen: queenEnding, depth: 18, milliseconds: 3000)
        guard case .mate(let moves) = winning.score else { Issue.record("no mate found"); return }
        #expect((8...10).contains(moves))

        let losing = try await Self.engine.search(
            fen: queenEnding, moves: [winning.move], depth: 18, milliseconds: 3000
        )
        guard case .mate(let against) = losing.score else { Issue.record("no mate found"); return }
        #expect(against < 0)
    }

    @Test(arguments: [
        ("", []),
        ("8/8/8/8/8/8/8/8 w - - 0 1", []),
        ("8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", ["c1c1"]),
        ("8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", ["hello"])
    ])
    func rejectsImpossiblePositions(fen: String, moves: [String]) async {
        await #expect(throws: StockfishError.invalidPosition) {
            try await Self.engine.search(fen: fen, moves: moves, depth: 5, milliseconds: 1000)
        }
    }

    @Test func treatsLimitsBelowOneAsOne() async throws {
        let clock = ContinuousClock()
        let elapsed = try await clock.measure {
            // Stockfish itself takes a depth of 0 for no limit.
            _ = try await Self.engine.search(fen: longSearch, depth: 0, milliseconds: 10_000)
            _ = try await Self.engine.search(fen: longSearch, depth: .min, milliseconds: .max)
            _ = try await Self.engine.search(fen: longSearch, depth: .max, milliseconds: 0)
        }
        #expect(elapsed < .seconds(2))
    }

    /// White wins only with b5. At a depth of 12, the engine still goes for Nf7 and sees nothing in it.
    private let hiddenWin = "7N/7p/p3P3/8/1P5k/8/6K1/3b4 w - - 0 1"

    @Test func goesOnUntilTheScoreIsGoodEnough() async throws {
        let short = try await Self.engine.search(fen: hiddenWin, depth: 12, milliseconds: 20_000)
        #expect(short.move == "h8f7")
        for enough in [100, 200] {
            let long = try await Self.engine.search(
                fen: hiddenWin, depth: 12, enough: enough, milliseconds: 20_000
            )
            #expect(long.move == "b4b5")
            guard case .centipawns(let score) = long.score else { Issue.record("no score"); return }
            #expect(score >= enough)
        }
    }

    @Test func aScoreThatIsGoodEnoughDoesNotEndTheSearchBeforeItsDepth() async throws {
        let plain = try await Self.engine.search(fen: queenEnding, depth: 10, milliseconds: 20_000)
        // Another position in between, so that both begin with a new game.
        _ = try await Self.engine.search(fen: longSearch, depth: 1, milliseconds: 1000)
        let withScore = try await Self.engine.search(fen: queenEnding, depth: 10, enough: 0, milliseconds: 20_000)
        #expect(plain == withScore)
    }

    /// Stockfish distrusts a mated score when the search is broken off, and goes back to the move before. So a search
    /// that only has a depth has to end by itself. Broken off, this one gives Ke4 and no mate.
    @Test func aLosingSideKeepsItsLastResult() async throws {
        // Another position first, so that this one begins with a new game.
        _ = try await Self.engine.search(fen: longSearch, depth: 1, milliseconds: 1000)
        let found = try await Self.engine.search(
            fen: "8/8/8/8/3k4/8/3QK3/8 b - - 0 1", depth: 15, milliseconds: 60_000
        )
        #expect(found.move == "d4e5")
        #expect(found.score == .mate(-11))
    }

    @Test func aMateCanBeAskedForInANumberOfMoves() async throws {
        // It is mate in 8, and the engine sees longer ones first.
        let found = try await Self.engine.search(
            fen: queenEnding, depth: 1, enough: 100_000 - 9, milliseconds: 20_000
        )
        guard case .mate(let moves) = found.score else { Issue.record("no mate found"); return }
        #expect((1...9).contains(moves))
    }

    @Test func timeEndsASearchWhoseScoreStaysTooLow() async throws {
        let elapsed = try await ContinuousClock().measure {
            // Black is lost.
            _ = try await Self.engine.search(
                fen: "8/3k4/8/8/8/8/2K5/2Q5 b - - 0 1", depth: 1, enough: 0, milliseconds: 300
            )
        }
        #expect(elapsed < .seconds(2))
    }

    /// The depth alone ends these searches, so what the engine remembers is all that could make a difference.
    @Test func anotherPositionStartsANewGame() async throws {
        let fens = [hiddenWin, "8/7r/R5p1/6p1/5pPk/5P1p/5P1K/8 w - - 0 1", queenEnding]
        func searchAll() async throws -> [StockfishResult] {
            var results: [StockfishResult] = []
            for fen in fens {
                results.append(try await Self.engine.search(fen: fen, depth: 14, milliseconds: 20_000))
            }
            return results
        }
        let first = try await searchAll()
        #expect(try await searchAll() == first)
    }

    @Test(arguments: [0, 100], [Int.min, .max])
    func cancellingTheTaskStopsTheSearch(delay: Int, enough: Int) async throws {
        let started = ContinuousClock.now
        let search = Task {
            try await Self.engine.search(fen: longSearch, depth: 100, enough: enough, milliseconds: 20_000)
        }
        try await Task.sleep(for: .milliseconds(delay))
        search.cancel()
        await #expect(throws: StockfishError.cancelled) { try await search.value }
        #expect(ContinuousClock.now - started < .seconds(2))

        // The engine still works afterwards.
        _ = try await Self.engine.search(fen: queenEnding, depth: 5, milliseconds: 1000)
    }

    @Test func completesEverySearchExactlyOnce() async throws {
        let (completions, continuation) = AsyncStream.makeStream(of: (Int, Bool).self)
        // Each odd search is cancelled while the others are queued, running or already finished.
        let searches = (0..<40).map { index in
            Self.engine.search(fen: longSearch, depth: 100, milliseconds: 20) { result in
                var wasCancelled = false
                if case .failure(.cancelled) = result { wasCancelled = true }
                continuation.yield((index, wasCancelled))
            }
        }
        for index in searches.indices where !index.isMultiple(of: 2) {
            try await Task.sleep(for: .milliseconds(5))
            searches[index].cancel()
            searches[index].cancel()
        }
        // Searches run in order, so once this one is done no other completion is outstanding.
        _ = try await Self.engine.search(fen: queenEnding, depth: 1, milliseconds: 1000)
        searches.forEach { $0.cancel() }
        continuation.finish()

        var finished: [Int] = []
        for await (index, wasCancelled) in completions {
            finished.append(index)
            #expect(!wasCancelled || !index.isMultiple(of: 2))
        }
        #expect(finished == Array(0..<40))
    }

    @Test func playsARookEndingToCheckmate() async throws {
        let start = "8/8/8/3k4/8/8/4K3/4R3 w - - 0 1"
        var moves: [String] = []
        var lastScore: StockfishScore?
        do {
            while moves.count < 60 {
                let reply = try await Self.engine.search(
                    fen: start, moves: moves, depth: 14, milliseconds: 1000
                )
                moves.append(reply.move)
                lastScore = reply.score
            }
            Issue.record("no checkmate after \(moves.count) half moves")
        } catch StockfishError.noLegalMoves {
            // Announcing mate in one and then finding no reply rules out stalemate.
            #expect(lastScore == .mate(1))
        }
    }

    @Test func refusesAMissingOrDamagedNetwork() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        #expect(sf_create(directory.path(percentEncoded: false)) == nil)

        try Data("damaged".utf8).write(to: directory.appending(path: "nn-61e7af4bb97d.nnue"))
        #expect(sf_create(directory.path(percentEncoded: false)) == nil)
    }
}
