@testable import Endgames
@preconcurrency import EndgameCore
import StockfishKit
import Testing

@Suite(.serialized) struct StockfishAdapterTests {
    private let adapter = StockfishAdapter()

    private func practise(
        _ start: PracticeStart, services: AppServices, _ body: (PracticeViewModel) async throws -> Void
    ) async throws {
        let model = try PracticeViewModel(services: services, start: start)
        let observation = Task { await model.observe() }
        defer { observation.cancel() }
        try await body(model)
    }

    @Test func findsTheWinningMove() async throws {
        let services = try AppServices.forTesting(engine: adapter)
        try await practise(.position(PositionId(category: 3, subcategory: 2, index: 4)), services: services) { model in
            model.send(.hint)
            try await eventually("Stockfish answers") { model.state.board.hint != nil }
            #expect(model.state.status.title == "Try Nf3")
        }
    }

    /// There is no move before the first one, so the square for en passant has to reach Stockfish with the position.
    @Test(arguments: [
        ("8/8/p6p/PpkP3P/2Pp4/8/2K5/8 w - b6 0 1", "Try axb6"),
        ("6nk/2p4p/3B1P1P/5KpP/8/8/8/8 w - g6 0 1", "Try hxg6")
    ])
    func takesEnPassantWithTheFirstMove(fen: String, hint: String) async throws {
        let services = try AppServices.forTesting(engine: adapter)
        try await practise(.custom(fen: fen, goal: .checkmate), services: services) { model in
            model.send(.hint)
            try await eventually("Stockfish answers") { model.state.board.hint != nil }
            #expect(model.state.status.title == hint)
        }
    }

    /// Stockfish runs one search at a time, so the next one can only finish early if the first was really stopped.
    @Test(arguments: [PracticeAction.stop, .nextPosition])
    func stoppingReachesStockfish(action: PracticeAction) async throws {
        let stockfish = try #require(adapter.stockfish)
        let services = try AppServices.forTesting(engine: adapter, searchSeconds: 30, searchDepth: 100)
        // An open position with limits far beyond this test, so the search runs until it is told to stop.
        try await practise(.position(PositionId(category: 1, subcategory: 3, index: 0)), services: services) { model in
            model.send(.hint)
            try await Task.sleep(for: .milliseconds(300))
            try #require(model.state.activity == .findingHint, "the search ended by itself")

            let stopped = ContinuousClock.now
            model.send(action)
            _ = try await stockfish.search(fen: "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", depth: 1, milliseconds: 100)
            // Far less than the 30 seconds of the first search, and enough for a slow machine.
            #expect(ContinuousClock.now - stopped < .seconds(10))
        }
    }

    @Test func aMissingEngineIsReported() async throws {
        let services = try AppServices.forTesting(engine: StockfishAdapter(stockfish: nil))
        try await practise(.position(PositionId(category: 0, subcategory: 0, index: 0)), services: services) { model in
            model.send(.hint)
            try await eventually("the failure shows") { model.state.status.title == "No move was found" }
        }
    }
}
