package me.efedaniel.chessendgames.domain.usecase

import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import me.efedaniel.chessendgames.data.repository.Tablebase
import me.efedaniel.chessendgames.data.repository.TablebaseResult
import me.efedaniel.chessendgames.domain.model.Game
import me.efedaniel.chessendgames.domain.model.Move
import kotlin.math.abs
import kotlin.math.sign

internal data class Advice(
    val move: Move,
    /** Expected result for the side to move. */
    val outlook: Outlook,
    /** Moves to mate once [move] has been played. Positive when the side that played it is the one mating. */
    val mateIn: Int?,
    /** The tablebase should have answered but could not be reached. */
    val tablebaseFailed: Boolean = false,
    /** The engine ran out of time before its score was what the search wanted. */
    val isDoubtful: Boolean = false,
) {
    enum class Outlook { WINNING, DRAWN, LOSING, UNKNOWN }
}

/** Picks the best move from the tablebase where it applies, and from the engine otherwise. */
internal class MoveAdvisor(
    private val engine: ChessEngine,
    private val tablebase: Tablebase,
) {
    suspend fun advise(game: Game, useTablebase: Boolean, limit: SearchLimit): Advice {
        if (!useTablebase || game.board.pieceCount > Tablebase.MAXIMUM_PIECES) return engineAdvice(game, limit)
        val result = try {
            tablebase.lookup(game.board.fen)
        } catch (_: Exception) {
            currentCoroutineContext().ensureActive()
            return engineAdvice(game, limit).copy(tablebaseFailed = true)
        } ?: return engineAdvice(game, limit)
        return adviceFrom(result, game, limit)
    }

    private suspend fun adviceFrom(result: TablebaseResult, game: Game, limit: SearchLimit): Advice {
        val outlook = outlookOf(result.category)
        if (outlook == Advice.Outlook.UNKNOWN) return engineAdvice(game, limit)

        fun accept(candidate: TablebaseResult.Candidate): Advice? {
            val move = Move.of(candidate.uci)?.takeIf(game.board::isLegal) ?: return null
            // The candidate's distance is in half-moves and for the opponent, after the move has been played. A mate
            // that the fifty-move rule prevents is no mate.
            val mateIn = candidate.dtm?.takeIf { it != 0 && outlook != Advice.Outlook.DRAWN }
            return Advice(move, outlook, mateIn?.let { -it.sign * ((abs(it) + 1) / 2) })
        }

        val wins = result.moves.filter { it.category == "loss" }
        // The tablebase lists moves best first, but that order is only exact when every winning move
        // has a known distance to mate.
        if (outlook == Advice.Outlook.WINNING && wins.all { it.dtm != null }) {
            result.moves.firstOrNull()?.let(::accept)?.let { return it }
        }

        val candidates = when (outlook) {
            Advice.Outlook.WINNING -> wins
            Advice.Outlook.DRAWN -> result.moves.filter { outlookOf(it.category) == Advice.Outlook.DRAWN }
            Advice.Outlook.LOSING, Advice.Outlook.UNKNOWN -> emptyList()
        }
        candidates.singleOrNull()?.let(::accept)?.let { return it }

        // Several moves keep the result, so let the engine choose the most testing one among them. As the result is
        // known, a score says nothing new, but a mate that has to come in time still needs to be found.
        val mateInTime = (limit.enough as? EngineScore.Mate)?.takeIf { outlook == Advice.Outlook.WINNING }
        val choice = engineAdvice(game, limit.copy(enough = mateInTime))
        if (candidates.isNotEmpty() && candidates.none { it.uci == choice.move.uci }) {
            // Best first is good enough for a draw, where the shortest distance to mate would be the worst choice.
            val best = if (outlook == Advice.Outlook.WINNING) {
                candidates.minBy { abs(it.dtm ?: Int.MAX_VALUE) }
            } else {
                candidates.first()
            }
            accept(best)?.let { return it.copy(isDoubtful = choice.isDoubtful) }
        }
        return choice.copy(outlook = outlook)
    }

    private suspend fun engineAdvice(game: Game, limit: SearchLimit): Advice {
        val reply = engine.bestMove(game.start.fen, game.history.map { it.move }, limit)
        val isDoubtful = limit.enough != null && (reply.score == null || reply.score < limit.enough)
        return Advice(reply.move, outlookOf(reply.score), mateInOf(reply.score), isDoubtful = isDoubtful)
    }

    /** The engine counts the move it chose as the first one when its own side is mating. */
    private fun mateInOf(score: EngineScore?): Int? =
        (score as? EngineScore.Mate)?.moves?.let { if (it > 0) it - 1 else it }?.takeIf { it != 0 }

    private fun outlookOf(score: EngineScore?): Advice.Outlook = when (score) {
        is EngineScore.Mate -> if (score.moves > 0) Advice.Outlook.WINNING else Advice.Outlook.LOSING
        is EngineScore.Centipawns -> when {
            score.value >= WINNING_THRESHOLD -> Advice.Outlook.WINNING
            score.value <= -WINNING_THRESHOLD -> Advice.Outlook.LOSING
            else -> Advice.Outlook.DRAWN
        }
        null -> Advice.Outlook.UNKNOWN
    }

    private fun outlookOf(category: String): Advice.Outlook = when (category) {
        "win" -> Advice.Outlook.WINNING
        "draw", "cursed-win", "blessed-loss" -> Advice.Outlook.DRAWN
        "loss" -> Advice.Outlook.LOSING
        else -> Advice.Outlook.UNKNOWN
    }

    private companion object {
        /** Below this many centipawns the engine does not consider the side to move to be winning. */
        const val WINNING_THRESHOLD = 15
    }
}
