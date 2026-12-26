package me.efedaniel.chessendgames.domain.usecase

import me.efedaniel.chessendgames.domain.model.Move

internal sealed interface EngineScore {
    /** Moves to mate. Positive when the side to move is the one mating. */
    data class Mate(val moves: Int) : EngineScore

    /** Hundredths of a pawn, from the side to move's point of view. */
    data class Centipawns(val value: Int) : EngineScore
}

internal data class EngineReply(val move: Move, val score: EngineScore?)

internal data class SearchLimit(val depth: Int, val milliseconds: Int) {
    companion object {
        val trivialPosition = SearchLimit(depth = 60, milliseconds = 1000)
    }
}

internal class EngineException(message: String) : Exception(message)

internal interface ChessEngine {
    /**
     * Searches the position reached by playing [moves] from [fen]. Cancelling the coroutine stops the search.
     *
     * @throws EngineException when the engine finds no move.
     */
    suspend fun bestMove(fen: String, moves: List<Move>, limit: SearchLimit): EngineReply
}
