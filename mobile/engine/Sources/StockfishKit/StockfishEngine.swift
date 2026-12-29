import CStockfish
import Foundation

public enum StockfishError: Error {
    /// The bundled network file is missing or damaged.
    case networkMissing
    /// The FEN is not a playable position, or one of the moves is not legal.
    case invalidPosition
    /// The side to move is checkmated or stalemated.
    case noLegalMoves
    case cancelled
}

/// From the side to move's point of view: negative when that side is losing.
public enum StockfishScore: Equatable, Sendable {
    case mate(Int)
    case centipawns(Int)
}

public struct StockfishResult: Equatable, Sendable {
    /// In UCI notation, such as `e2e4` or `e7e8q`.
    public let move: String
    public let score: StockfishScore?
}

/// A search that has been queued or is running.
public final class StockfishSearch: @unchecked Sendable {
    fileprivate let engine: StockfishEngine
    fileprivate let token = sf_token_create()!

    fileprivate init(engine: StockfishEngine) { self.engine = engine }

    deinit { sf_token_destroy(token) }

    /// Ends the search early with `StockfishError.cancelled`. Does nothing once it has finished.
    public func cancel() { sf_cancel(engine.pointer, token) }
}

/// Stockfish running inside the app. Searches are queued and run one at a time.
public final class StockfishEngine: @unchecked Sendable {
    fileprivate let pointer: OpaquePointer
    // The same priority as Stockfish's own thread, which this queue waits for.
    private let queue = DispatchQueue(label: "stockfish", qos: .default)

    public init() throws {
        guard let directory = Bundle.module.resourceURL,
              let pointer = sf_create(directory.path(percentEncoded: false)) else {
            throw StockfishError.networkMissing
        }
        self.pointer = pointer
    }

    deinit { sf_destroy(pointer) }

    /// Finds the best move after `moves` have been played from `fen`. Stops at `depth` or after
    /// `milliseconds`, whichever comes first. With `enough`, it goes on beyond `depth` until the score is at least that
    /// good, in centipawns. There, a mate in 3 counts as 100,000 - 3. Throws `StockfishError`.
    ///
    /// The engine remembers what it has found until a search starts from another `fen`.
    public func search(
        fen: String, moves: [String] = [], depth: Int, enough: Int = .min, milliseconds: Int
    ) async throws -> StockfishResult {
        let search = StockfishSearch(engine: self)
        let result = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                start(search, fen: fen, moves: moves, depth: depth, enough: enough, milliseconds: milliseconds) {
                    continuation.resume(returning: $0)
                }
            }
        } onCancel: {
            search.cancel()
        }
        return try result.get()
    }

    /// The same search for callers without Swift concurrency. `completion` is called exactly once,
    /// on a background queue, whether the search finishes, fails or is cancelled.
    @discardableResult
    public func search(
        fen: String, moves: [String] = [], depth: Int, enough: Int = .min, milliseconds: Int,
        completion: @escaping @Sendable (Result<StockfishResult, StockfishError>) -> Void
    ) -> StockfishSearch {
        let search = StockfishSearch(engine: self)
        start(
            search, fen: fen, moves: moves, depth: depth, enough: enough, milliseconds: milliseconds,
            completion: completion
        )
        return search
    }

    private func start(
        _ search: StockfishSearch, fen: String, moves: [String], depth: Int, enough: Int, milliseconds: Int,
        completion: @escaping @Sendable (Result<StockfishResult, StockfishError>) -> Void
    ) {
        queue.async {
            completion(self.run(
                search, fen: fen, moves: moves, depth: depth, enough: enough, milliseconds: milliseconds
            ))
        }
    }

    private func run(
        _ search: StockfishSearch, fen: String, moves: [String], depth: Int, enough: Int, milliseconds: Int
    ) -> Result<StockfishResult, StockfishError> {
        let texts = moves.map { strdup($0) }
        defer { texts.forEach { free($0) } }

        var result = sf_result()
        let status = sf_search(
            pointer, fen, texts.map { UnsafePointer($0) }, Int32(texts.count),
            Int32(clamping: depth), Int32(clamping: enough), Int32(clamping: milliseconds),
            search.token, &result
        )
        switch status {
        case SF_FOUND: break
        case SF_NO_LEGAL_MOVES: return .failure(.noLegalMoves)
        case SF_CANCELLED: return .failure(.cancelled)
        default: return .failure(.invalidPosition)
        }

        let move = withUnsafeBytes(of: result.move) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
        var score: StockfishScore?
        if result.has_score {
            score = result.is_mate ? .mate(Int(result.score)) : .centipawns(Int(result.score))
        }
        return .success(StockfishResult(move: move, score: score))
    }
}
