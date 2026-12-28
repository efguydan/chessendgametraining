@preconcurrency import EndgameCore
import StockfishKit

/// Gives the shared code its chess engine.
nonisolated final class StockfishAdapter: PlatformEngine {
    /// `nil` when the engine could not start. Every search then fails, which the shared code reports to the player.
    let stockfish: StockfishEngine?

    init(stockfish: StockfishEngine? = try? StockfishEngine()) {
        self.stockfish = stockfish
    }

    func search(
        fen: String, moves: [String], depth: Int32, enough: Int32, milliseconds: Int32, completion: SearchCompletion
    ) -> any SearchHandle {
        guard let stockfish else {
            completion.failed()
            return Handle(search: nil)
        }
        let search = stockfish.search(
            fen: fen, moves: moves, depth: Int(depth), enough: Int(enough), milliseconds: Int(milliseconds)
        ) { result in
            switch result {
            case .success(let found):
                switch found.score {
                case .mate(let moves): completion.found(move: found.move, mateIn: Int32(clamping: moves))
                case .centipawns(let value): completion.found(move: found.move, centipawns: Int32(clamping: value))
                case nil: completion.found(move: found.move)
                }
            case .failure:
                completion.failed()
            }
        }
        return Handle(search: search)
    }

    private final class Handle: SearchHandle {
        private let search: StockfishSearch?

        init(search: StockfishSearch?) { self.search = search }

        func cancel() { search?.cancel() }
    }
}
