package me.efedaniel.chessendgames.domain.model

/** A move that the player has made while the opponent was still thinking. It waits for the reply. */
public data class Premove(
    /** Stays the same while the premoves before this one are played. */
    val id: Int,
    val move: Move,
    /** What arrives on the square: the piece that moves, or what a pawn becomes. */
    val piece: Piece,
    /** What the rook does when this is castling. */
    val rookMove: Move?,
    /** Such as `Kf3`. Without a check sign, because nobody knows the position it will be played in. */
    val san: String,
)

/** Where the [queue] of premoves takes the pieces of [side] on [board], as if the opponent did not move at all. */
internal class PremovePlan(private val board: Board, private val side: Side, private val queue: List<Premove>) {

    /** The position before the first premove, and after each of them. */
    private val steps: List<Board> = queue.runningFold(board) { planned, next -> planned.planning(next.move, side) }

    /** Everything that can be added to the queue. */
    val moves: List<Move>
        get() = Square.all.flatMap { square -> lengthBefore(square)?.let { steps[it].premoves(square) }.orEmpty() }

    /** The queue with [move] in it, or `null` when no piece can go there. */
    fun adding(move: Move, id: Int): List<Premove>? {
        val length = lengthBefore(move.from) ?: return null
        val planned = steps[length]
        val piece = planned[move.from] ?: return null
        val san = planned.premoveSan(move) ?: return null
        if (move !in planned.premoves(move.from)) return null
        val arriving = move.promotion?.let { Piece(it, side) } ?: piece
        return queue.take(length) + Premove(id, move, arriving, planned.rookMove(move), san)
    }

    /**
     * How many premoves stay when the piece on [square] gets another one, or `null` when there is no piece to move.
     *
     * From where the plan leaves a piece, a premove joins the end of the queue. From a square that the plan empties,
     * it replaces the premove that took the piece away, and with it all that built on that.
     */
    private fun lengthBefore(square: Square): Int? {
        fun Board.hasPiece() = this[square]?.side == side
        if (steps.last().hasPiece()) return queue.size
        return (steps.indexOfFirst { !it.hasPiece() } - 1).takeIf { it >= 0 }
    }
}
