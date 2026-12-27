package me.efedaniel.chessendgames.domain.model

public enum class GameEnd {
    CHECKMATE,
    STALEMATE,
    INSUFFICIENT_MATERIAL,
    THREEFOLD_REPETITION,
    FIFTY_MOVES,

    /** The player accepted the opponent's offer of a draw. */
    AGREEMENT,
}

public data class PlayedMove(
    val move: Move,
    /** Standard algebraic notation, such as `Rae1+`. */
    val san: String,
    val side: Side,
    val isCapture: Boolean,
    /** The position after the move. */
    val board: Board,
)

/** A line of play from a starting position. Keeps the history needed for repetition and PGN. */
internal data class Game(
    val start: Board,
    val history: List<PlayedMove> = emptyList(),
    /** Both sides agreed to a draw in the last position. */
    val isDrawAgreed: Boolean = false,
) {

    constructor(fen: String) : this(Board(fen))

    val board: Board get() = history.lastOrNull()?.board ?: start

    /** Returns the game with [move] added, or `null` if the move is not legal. */
    fun playing(move: Move): Game? {
        val current = board
        val next = current.playing(move) ?: return null
        val san = current.san(move) ?: return null
        val played = PlayedMove(move, san, current.sideToMove, current.isCapture(move), next)
        return copy(history = history + played, isDrawAgreed = false)
    }

    val isThreefoldRepetition: Boolean
        get() {
            val key = board.positionKey
            val earlier = history.count { it.board.positionKey == key }
            return earlier + (if (start.positionKey == key) 1 else 0) >= 3
        }

    /**
     * Why the game is over, or `null` while it is still going.
     *
     * @param countsRepetition Pass `false` to let the player carry on after a threefold repetition.
     */
    fun end(countsRepetition: Boolean = true): GameEnd? {
        val board = board
        return when {
            !board.hasLegalMoves -> if (board.isCheck) GameEnd.CHECKMATE else GameEnd.STALEMATE
            board.hasInsufficientMaterial -> GameEnd.INSUFFICIENT_MATERIAL
            countsRepetition && isThreefoldRepetition -> GameEnd.THREEFOLD_REPETITION
            board.halfmoveClock >= 100 -> GameEnd.FIFTY_MOVES
            isDrawAgreed -> GameEnd.AGREEMENT
            else -> null
        }
    }

    val pgn: String
        get() {
            val tokens = mutableListOf<String>()
            var number = start.fullmoveNumber
            history.forEachIndexed { index, played ->
                if (played.side == Side.WHITE) {
                    tokens += "$number."
                } else if (index == 0) {
                    tokens += "$number..."
                }
                tokens += played.san
                if (played.side == Side.BLACK) number += 1
            }
            tokens += when (end()) {
                GameEnd.CHECKMATE -> if (board.sideToMove == Side.WHITE) "0-1" else "1-0"
                null -> "*"
                else -> "1/2-1/2"
            }
            return "[SetUp \"1\"]\n[FEN \"${start.fen}\"]\n\n" + tokens.joinToString(" ")
        }
}
