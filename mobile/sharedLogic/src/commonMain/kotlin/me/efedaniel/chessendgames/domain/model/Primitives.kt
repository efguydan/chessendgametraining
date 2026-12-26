package me.efedaniel.chessendgames.domain.model

public enum class Side(
    /** How FEN writes this side: `w` or `b`. */
    public val code: String,
) {
    WHITE("w"),
    BLACK("b");

    public val opposite: Side get() = if (this == WHITE) BLACK else WHITE

    /** Rank direction in which this side's pawns advance. */
    internal val forward: Int get() = if (this == WHITE) 1 else -1
    internal val homeRank: Int get() = if (this == WHITE) 0 else 7
    internal val pawnRank: Int get() = if (this == WHITE) 1 else 6
    internal val promotionRank: Int get() = if (this == WHITE) 7 else 0
}

public enum class PieceKind(
    /** The lower-case letter FEN and engines use, such as `n` for a knight. */
    public val code: String,
) {
    PAWN("p"),
    KNIGHT("n"),
    BISHOP("b"),
    ROOK("r"),
    QUEEN("q"),
    KING("k");

    internal companion object {
        val promotions: List<PieceKind> = listOf(QUEEN, ROOK, BISHOP, KNIGHT)

        fun of(code: String): PieceKind? = entries.firstOrNull { it.code == code }
    }
}

public data class Piece(val kind: PieceKind, val side: Side) {
    internal val fen: String get() = if (side == Side.WHITE) kind.code.uppercase() else kind.code

    internal companion object {
        fun of(fen: Char): Piece? {
            val kind = PieceKind.of(fen.lowercase()) ?: return null
            return Piece(kind, if (fen.isUpperCase()) Side.WHITE else Side.BLACK)
        }
    }
}

public data class Square(
    /** a1 = 0, b1 = 1, ... h8 = 63. */
    val index: Int,
) {
    init {
        require(index in 0..63) { "no square $index" }
    }

    public constructor(file: Int, rank: Int) : this(rank * 8 + file)

    public val file: Int get() = index and 7
    public val rank: Int get() = index shr 3
    public val isLight: Boolean get() = (file + rank) % 2 == 1
    public val fileName: String get() = ('a' + file).toString()
    public val rankName: String get() = (rank + 1).toString()

    /** The square's name, such as `e4`. */
    override fun toString(): String = fileName + rankName

    internal fun offset(files: Int, ranks: Int): Square? {
        val newFile = file + files
        val newRank = rank + ranks
        return if (newFile in 0..7 && newRank in 0..7) all[newRank * 8 + newFile] else null
    }

    internal companion object {
        val all: List<Square> = List(64) { Square(it) }

        fun of(name: String): Square? {
            if (name.length != 2 || name[0] !in 'a'..'h' || name[1] !in '1'..'8') return null
            return all[(name[1] - '1') * 8 + (name[0] - 'a')]
        }
    }
}

public data class Move(
    val from: Square,
    val to: Square,
    val promotion: PieceKind?,
) {
    public constructor(from: Square, to: Square) : this(from, to, null)

    /** Engine notation such as `e2e4` or `e7e8q`. */
    public val uci: String get() = "$from$to${promotion?.code.orEmpty()}"

    override fun toString(): String = uci

    internal companion object {
        /** Parses engine notation such as `e2e4` or `e7e8q`. */
        fun of(uci: String): Move? {
            if (uci.length !in 4..5) return null
            val from = Square.of(uci.substring(0, 2)) ?: return null
            val to = Square.of(uci.substring(2, 4)) ?: return null
            if (uci.length == 4) return Move(from, to)
            val promotion = PieceKind.of(uci.substring(4)) ?: return null
            return if (promotion in PieceKind.promotions) Move(from, to, promotion) else null
        }
    }
}
