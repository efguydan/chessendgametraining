package me.efedaniel.chessendgames.domain.usecase

import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Move

internal sealed interface EngineScore : Comparable<EngineScore> {
    /** Moves to mate. Positive when the side to move is the one mating. */
    data class Mate(val moves: Int) : EngineScore

    /** Hundredths of a pawn, from the side to move's point of view. */
    data class Centipawns(val value: Int) : EngineScore

    /** Every score on one scale, in hundredths of a pawn. The quicker a mate, the better for the side that mates. */
    val onOneScale: Int
        get() = when (this) {
            is Centipawns -> value
            is Mate -> if (moves > 0) MATE - moves else -MATE - moves
        }

    override fun compareTo(other: EngineScore): Int = onOneScale.compareTo(other.onOneScale)

    private companion object {
        /** Far beyond every score that is no mate. */
        const val MATE = 100_000
    }
}

internal data class EngineReply(val move: Move, val score: EngineScore?)

/**
 * When a search ends: at [depth] or after [milliseconds], whichever comes first. With [enough], reaching [depth] ends it
 * only once the score is at least that good for the side to move.
 */
internal data class SearchLimit(val depth: Int, val milliseconds: Int, val enough: EngineScore? = null) {
    companion object {
        val trivialPosition = SearchLimit(depth = 60, milliseconds = 1000)

        /**
         * For a hint or for solving. The opponent's strength has no say in it. Most searches end at the depth, within a
         * second or two. One whose score does not fit the [goal] goes on, because then its move may give the goal away.
         *
         * @param movesLeft The mate must be delivered within this many moves.
         * @param isGoalInSight `false` when such a search has already ended without a score that fits. The goal is
         * then likely to be out of reach, and not worth the whole time at every move.
         */
        fun help(goal: Goal, movesLeft: Int?, isGoalInSight: Boolean): SearchLimit = SearchLimit(
            depth = 20,
            milliseconds = if (isGoalInSight) 8000 else 2000,
            enough = when (goal) {
                Goal.CHECKMATE -> movesLeft?.takeIf { it > 0 }?.let(EngineScore::Mate) ?: EngineScore.Centipawns(200)
                Goal.DRAW -> EngineScore.Centipawns(-100)
            },
        )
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
