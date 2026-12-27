package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.CancellableContinuation
import kotlinx.coroutines.suspendCancellableCoroutine
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.usecase.ChessEngine
import me.efedaniel.chessendgames.domain.usecase.EngineException
import me.efedaniel.chessendgames.domain.usecase.EngineReply
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlin.native.ObjCName

/**
 * The chess engine, implemented by the app.
 *
 * It uses callbacks rather than a suspend function so that cancelling a search reaches the app's own object.
 */
public interface PlatformEngine {
    /**
     * Starts a search and returns without waiting for it. Called on the main thread.
     *
     * @param fen The starting position.
     * @param moves The moves played from [fen], in engine notation such as `e7e8q`.
     * @param depth Stop after searching this many half-moves deep.
     * @param milliseconds Stop after this long.
     * @param completion Takes the result, from any thread. Ignored once the search is cancelled.
     */
    public fun search(
        fen: String,
        moves: List<String>,
        depth: Int,
        milliseconds: Int,
        completion: SearchCompletion,
    ): SearchHandle
}

public interface SearchHandle {
    /** Stops the search. Called at most once, from any thread, and possibly just after the search has finished. */
    public fun cancel()
}

/** Takes the result of one search. Call exactly one of its methods, once. */
public class SearchCompletion internal constructor(private val continuation: CancellableContinuation<EngineReply>) {

    /** The engine chose [move] but has no score for it. */
    public fun found(move: String): Unit = finish(move, score = null)

    /** @param mateIn Moves to mate. Positive when the side to move is the one mating. */
    @ObjCName("found")
    public fun foundMate(move: String, mateIn: Int): Unit = finish(move, EngineScore.Mate(mateIn))

    /** @param centipawns Hundredths of a pawn, from the side to move's point of view. */
    @ObjCName("found")
    public fun foundScore(move: String, centipawns: Int): Unit = finish(move, EngineScore.Centipawns(centipawns))

    /** The engine found no move. */
    public fun failed(): Unit = finish(EngineException("the engine found no move"))

    private fun finish(move: String, score: EngineScore?) {
        val parsed = Move.of(move) ?: return finish(EngineException("the engine answered '$move'"))
        if (continuation.isActive) continuation.resume(EngineReply(parsed, score))
    }

    private fun finish(error: EngineException) {
        if (continuation.isActive) continuation.resumeWithException(error)
    }
}

internal class PlatformChessEngine(private val engine: PlatformEngine) : ChessEngine {
    override suspend fun bestMove(fen: String, moves: List<Move>, limit: SearchLimit): EngineReply =
        suspendCancellableCoroutine { continuation ->
            val handle = engine.search(
                fen, moves.map { it.uci }, limit.depth, limit.milliseconds, SearchCompletion(continuation),
            )
            continuation.invokeOnCancellation { handle.cancel() }
        }
}
