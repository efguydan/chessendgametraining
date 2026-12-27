package me.efedaniel.chessendgames.domain.model

import kotlin.math.abs
import kotlin.native.ObjCName

/** A text that does not describe a position that can be played. */
public sealed class FenException(message: String) : Exception(message) {
    public class Malformed internal constructor(message: String) : FenException(message)
    public class IllegalPosition internal constructor(message: String) : FenException(message)
}

public data class PlacedPiece(val square: Square, val piece: Piece)

/** A single chess position with full move legality. Immutable: playing a move returns a new board. */
public class Board private constructor(
    private val squares: Array<Piece?>,
    public val sideToMove: Side,
    private val castling: CastlingRights,
    /** Only set when an en passant capture is actually legal, so equal positions compare equal. */
    internal val enPassant: Square?,
    internal val halfmoveClock: Int,
    internal val fullmoveNumber: Int,
) {
    private constructor(other: Board) : this(
        other.squares, other.sideToMove, other.castling, other.enPassant, other.halfmoveClock, other.fullmoveNumber,
    )

    @Throws(FenException::class)
    public constructor(fen: String) : this(parse(fen))

    @ObjCName("piece")
    public operator fun get(@ObjCName("at") square: Square): Piece? = squares[square.index]

    public val pieces: List<PlacedPiece>
        get() = Square.all.mapNotNull { square -> this[square]?.let { PlacedPiece(square, it) } }

    internal val pieceCount: Int get() = squares.count { it != null }

    override fun equals(other: Any?): Boolean = this === other || other is Board &&
        squares.contentEquals(other.squares) &&
        sideToMove == other.sideToMove &&
        castling == other.castling &&
        enPassant == other.enPassant &&
        halfmoveClock == other.halfmoveClock &&
        fullmoveNumber == other.fullmoveNumber

    override fun hashCode(): Int = 31 * squares.contentHashCode() + sideToMove.hashCode()

    override fun toString(): String = fen

    // region FEN

    public val fen: String get() = "$positionKey $halfmoveClock $fullmoveNumber"

    /** The part of the FEN that decides whether two positions count as a repetition. */
    internal val positionKey: String
        get() = buildString {
            for (rank in 7 downTo 0) {
                var empty = 0
                for (file in 0..7) {
                    val piece = squares[rank * 8 + file]
                    if (piece == null) {
                        empty += 1
                    } else {
                        if (empty > 0) append(empty)
                        empty = 0
                        append(piece.fen)
                    }
                }
                if (empty > 0) append(empty)
                if (rank > 0) append('/')
            }
            append(' ').append(sideToMove.code)
            append(' ').append(castling.fen)
            append(' ').append(enPassant ?: "-")
        }

    // endregion

    // region Attacks

    private fun holds(square: Square, kind: PieceKind, side: Side): Boolean {
        val piece = squares[square.index] ?: return false
        return piece.kind == kind && piece.side == side
    }

    private fun isAttacked(square: Square, by: Side): Boolean {
        for (file in sideways) {
            val origin = square.offset(file, -by.forward)
            if (origin != null && holds(origin, PieceKind.PAWN, by)) return true
        }
        for ((file, rank) in jumps) {
            val origin = square.offset(file, rank)
            if (origin != null && holds(origin, PieceKind.KNIGHT, by)) return true
        }
        for ((file, rank) in around) {
            val origin = square.offset(file, rank)
            if (origin != null && holds(origin, PieceKind.KING, by)) return true
        }
        return isAttacked(square, by, straight, slider = PieceKind.ROOK) ||
            isAttacked(square, by, diagonal, slider = PieceKind.BISHOP)
    }

    private fun isAttacked(square: Square, by: Side, along: List<Step>, slider: PieceKind): Boolean {
        for ((file, rank) in along) {
            var next = square.offset(file, rank)
            while (next != null) {
                val piece = this[next]
                if (piece != null) {
                    if (piece.side == by && (piece.kind == slider || piece.kind == PieceKind.QUEEN)) return true
                    break
                }
                next = next.offset(file, rank)
            }
        }
        return false
    }

    public fun kingSquare(@ObjCName("of") side: Side): Square? =
        Square.all.firstOrNull { holds(it, PieceKind.KING, side) }

    private fun isInCheck(side: Side): Boolean {
        val king = kingSquare(side) ?: return false
        return isAttacked(king, by = side.opposite)
    }

    /** The side to move is in check. */
    public val isCheck: Boolean get() = isInCheck(sideToMove)

    // endregion

    // region Move generation

    internal fun legalMoves(): List<Move> = Square.all.flatMap(::legalMoves)

    internal fun legalMoves(from: Square): List<Move> {
        val piece = this[from]
        if (piece == null || piece.side != sideToMove) return emptyList()
        return pseudoLegalMoves(from, piece).filter { !playingUnchecked(it).isInCheck(sideToMove) }
    }

    internal val hasLegalMoves: Boolean get() = Square.all.any { legalMoves(it).isNotEmpty() }

    internal fun isLegal(move: Move): Boolean = move in legalMoves(move.from)

    private fun pseudoLegalMoves(origin: Square, piece: Piece): List<Move> = when (piece.kind) {
        PieceKind.PAWN -> pawnMoves(origin, piece.side)
        PieceKind.KNIGHT -> stepMoves(origin, piece.side, jumps)
        PieceKind.BISHOP -> slideMoves(origin, piece.side, diagonal)
        PieceKind.ROOK -> slideMoves(origin, piece.side, straight)
        PieceKind.QUEEN -> slideMoves(origin, piece.side, around)
        PieceKind.KING -> stepMoves(origin, piece.side, around) + castlingMoves(piece.side)
    }

    private fun stepMoves(origin: Square, side: Side, steps: List<Step>): List<Move> =
        steps.mapNotNull { (file, rank) ->
            origin.offset(file, rank)?.takeIf { this[it]?.side != side }?.let { Move(origin, it) }
        }

    private fun slideMoves(origin: Square, side: Side, directions: List<Step>): List<Move> = buildList {
        for ((file, rank) in directions) {
            var next = origin.offset(file, rank)
            while (next != null) {
                val blocker = this@Board[next]
                if (blocker?.side != side) add(Move(origin, next))
                if (blocker != null) break
                next = next.offset(file, rank)
            }
        }
    }

    private fun pawnMoves(origin: Square, side: Side): List<Move> {
        val targets = mutableListOf<Square>()
        val single = origin.offset(0, side.forward)
        if (single != null && this[single] == null) {
            targets += single
            val double = single.offset(0, side.forward)
            if (origin.rank == side.pawnRank && double != null && this[double] == null) targets += double
        }
        for (file in sideways) {
            val target = origin.offset(file, side.forward) ?: continue
            val occupant = this[target]
            if (occupant?.side == side.opposite || (target == enPassant && occupant == null)) targets += target
        }
        return targets.flatMap { pawnMove(origin, it, side) }
    }

    /** One move, or one for each piece the pawn can become. */
    private fun pawnMove(origin: Square, target: Square, side: Side): List<Move> =
        if (target.rank == side.promotionRank) {
            PieceKind.promotions.map { Move(origin, target, it) }
        } else {
            listOf(Move(origin, target))
        }

    private fun castlingMoves(side: Side): List<Move> {
        fun square(file: Int) = Square(file, side.homeRank)

        val king = square(4)
        if (!holds(king, PieceKind.KING, side) || isAttacked(king, by = side.opposite)) return emptyList()

        fun isOpen(empty: IntRange, safe: IntRange, rookFile: Int): Boolean =
            holds(square(rookFile), PieceKind.ROOK, side) &&
                empty.all { this[square(it)] == null } &&
                safe.none { isAttacked(square(it), by = side.opposite) }

        return buildList {
            if (CastlingRights.kingSide(side) in castling && isOpen(empty = 5..6, safe = 5..6, rookFile = 7)) {
                add(Move(king, square(6)))
            }
            if (CastlingRights.queenSide(side) in castling && isOpen(empty = 1..3, safe = 2..3, rookFile = 0)) {
                add(Move(king, square(2)))
            }
        }
    }

    // endregion

    // region Premoves

    /**
     * What the piece on [from] could do by the way it moves, whatever stands in the way now and whoever is to move.
     * The position will have changed by the time the move is played. That includes going to a square of its own side,
     * to recapture there.
     */
    internal fun premoves(from: Square): List<Move> {
        val piece = this[from] ?: return emptyList()
        val moves = when (piece.kind) {
            PieceKind.PAWN -> pawnPremoves(from, piece.side)
            PieceKind.KNIGHT -> jumps.mapNotNull { (file, rank) -> from.offset(file, rank)?.let { Move(from, it) } }
            PieceKind.BISHOP -> slidePremoves(from, diagonal)
            PieceKind.ROOK -> slidePremoves(from, straight)
            PieceKind.QUEEN -> slidePremoves(from, around)
            PieceKind.KING -> around.mapNotNull { (file, rank) -> from.offset(file, rank)?.let { Move(from, it) } } +
                castlingPremoves(from, piece.side)
        }
        // A king is never captured, so there is nothing to recapture on its square.
        return moves.filter { !holds(it.to, PieceKind.KING, piece.side) }
    }

    private fun slidePremoves(origin: Square, directions: List<Step>): List<Move> =
        directions.flatMap { (file, rank) ->
            generateSequence(origin.offset(file, rank)) { it.offset(file, rank) }.map { Move(origin, it) }
        }

    private fun pawnPremoves(origin: Square, side: Side): List<Move> {
        val double = if (origin.rank == side.pawnRank) origin.offset(0, 2 * side.forward) else null
        val targets = listOfNotNull(double) + (-1..1).mapNotNull { origin.offset(it, side.forward) }
        return targets.flatMap { pawnMove(origin, it, side) }
    }

    private fun castlingPremoves(origin: Square, side: Side): List<Move> {
        if (origin != Square(4, side.homeRank)) return emptyList()
        fun hasRook(file: Int) = holds(Square(file, side.homeRank), PieceKind.ROOK, side)
        return buildList {
            if (CastlingRights.kingSide(side) in castling && hasRook(7)) add(Move(origin, Square(6, side.homeRank)))
            if (CastlingRights.queenSide(side) in castling && hasRook(0)) add(Move(origin, Square(2, side.homeRank)))
        }
    }

    /**
     * The position as it would be if [side] could play [premove] now, without a reply. Nothing changes when the piece
     * is no longer there. Whose turn it is means nothing in it.
     */
    internal fun planning(premove: Move, side: Side): Board =
        if (this[premove.from]?.side == side) playingUnchecked(premove) else this

    /** What the rook does when [move] is castling, and `null` for any other move. */
    internal fun rookMove(move: Move): Move? {
        if (this[move.from]?.kind != PieceKind.KING || abs(move.to.file - move.from.file) != 2) return null
        val isKingSide = move.to.file == 6
        return Move(Square(if (isKingSide) 7 else 0, move.from.rank), Square(if (isKingSide) 5 else 3, move.from.rank))
    }

    // endregion

    // region Playing moves

    /** Returns the position after [move], or `null` if the move is not legal. */
    internal fun playing(move: Move): Board? =
        if (isLegal(move)) playingUnchecked(move).withoutUnusableEnPassant() else null

    /** Whether [move] takes a piece, including en passant. */
    internal fun isCapture(move: Move): Boolean =
        this[move.to] != null || (this[move.from]?.kind == PieceKind.PAWN && move.from.file != move.to.file)

    private fun playingUnchecked(move: Move): Board {
        val piece = this[move.from] ?: return this
        val side = piece.side
        val next = squares.copyOf()
        var rights = castling

        if (piece.kind == PieceKind.PAWN && move.to == enPassant && move.from.file != move.to.file) {
            next[Square(move.to.file, move.from.rank).index] = null
        }
        next[move.from.index] = null
        next[move.to.index] = move.promotion?.let { Piece(it, side) } ?: piece

        if (piece.kind == PieceKind.KING) {
            rookMove(move)?.let { rook ->
                next[rook.from.index] = null
                next[rook.to.index] = Piece(PieceKind.ROOK, side)
            }
            rights = rights - CastlingRights.kingSide(side) - CastlingRights.queenSide(side)
        }
        for (square in listOf(move.from, move.to)) {
            when (square.index) {
                0 -> rights -= CastlingRights.whiteQueen
                7 -> rights -= CastlingRights.whiteKing
                56 -> rights -= CastlingRights.blackQueen
                63 -> rights -= CastlingRights.blackKing
            }
        }

        val isDoublePush = piece.kind == PieceKind.PAWN && abs(move.to.rank - move.from.rank) == 2
        return Board(
            squares = next,
            sideToMove = side.opposite,
            castling = rights,
            enPassant = if (isDoublePush) move.from.offset(0, side.forward) else null,
            halfmoveClock = if (piece.kind == PieceKind.PAWN || isCapture(move)) 0 else halfmoveClock + 1,
            fullmoveNumber = if (side == Side.BLACK) fullmoveNumber + 1 else fullmoveNumber,
        )
    }

    private fun withoutUnusableEnPassant(): Board {
        val target = enPassant ?: return this
        val isUsable = sideways.any { file ->
            val origin = target.offset(file, -sideToMove.forward)
            origin != null && holds(origin, PieceKind.PAWN, sideToMove) && legalMoves(origin).any { it.to == target }
        }
        return if (isUsable) this else Board(squares, sideToMove, castling, null, halfmoveClock, fullmoveNumber)
    }

    /**
     * The double step of a pawn that the side to move can answer by taking [enPassant], and which was the last move.
     * `null` also when that cannot have been: the pawn came past two squares that are empty now, and before it moved,
     * the king of the side to move now was not in check.
     */
    internal val doubleStep: Move?
        get() {
            val passed = enPassant?.takeIf { it.rank == if (sideToMove == Side.WHITE) 5 else 2 } ?: return null
            val from = passed.offset(0, sideToMove.forward) ?: return null
            val to = passed.offset(0, -sideToMove.forward) ?: return null
            val pawn = this[to]
            if (this[passed] != null || this[from] != null || pawn != Piece(PieceKind.PAWN, sideToMove.opposite)) {
                return null
            }
            val before = squares.copyOf()
            before[from.index] = pawn
            before[to.index] = null
            val wasInCheck = Board(before, sideToMove.opposite, castling, null, halfmoveClock, fullmoveNumber)
                .isInCheck(sideToMove)
            return if (wasInCheck) null else Move(from, to)
        }

    // endregion

    // region Notation and material

    /** Standard algebraic notation for a legal move, e.g. `Rae1+`. */
    internal fun san(move: Move): String? {
        val piece = this[move.from] ?: return null
        val next = playing(move) ?: return null
        val check = if (!next.isCheck) "" else if (next.hasLegalMoves) "+" else "#"
        return notation(move, piece, disambiguation(move, piece)) + check
    }

    /** The legal move that [san] writes as [text], to the letter. */
    internal fun move(text: String): Move? = legalMoves()
        // Writing a move is slow, so only the ones that can match. Castling does not name a square.
        .filter { it.to.toString() in text || rookMove(it) != null }
        .firstOrNull { san(it) == text }

    /** Like [san], but without a check sign, because nobody knows the position a premove will be played in. */
    internal fun premoveSan(move: Move): String? = this[move.from]?.let { notation(move, it, disambiguation = "") }

    private fun notation(move: Move, piece: Piece, disambiguation: String): String = buildString {
        if (rookMove(move) != null) {
            append(if (move.to.file == 6) "O-O" else "O-O-O")
            return@buildString
        }
        val isCapture = isCapture(move)
        if (piece.kind == PieceKind.PAWN) {
            if (isCapture) append(move.from.fileName)
        } else {
            append(piece.kind.code.uppercase()).append(disambiguation)
        }
        if (isCapture) append('x')
        append(move.to)
        if (move.promotion != null) append('=').append(move.promotion.code.uppercase())
    }

    private fun disambiguation(move: Move, piece: Piece): String {
        val rivals = Square.all.filter { origin ->
            origin != move.from && this[origin] == piece && legalMoves(origin).any { it.to == move.to }
        }
        return when {
            rivals.isEmpty() -> ""
            rivals.none { it.file == move.from.file } -> move.from.fileName
            rivals.none { it.rank == move.from.rank } -> move.from.rankName
            else -> move.from.toString()
        }
    }

    /** Neither side can ever give mate: bare kings, one minor piece, or only same-coloured bishops. */
    internal val hasInsufficientMaterial: Boolean
        get() {
            val others = pieces.filter { it.piece.kind != PieceKind.KING }
            if (others.isEmpty()) return true
            if (others.size == 1) return others[0].piece.kind in listOf(PieceKind.KNIGHT, PieceKind.BISHOP)
            return others.all { it.piece.kind == PieceKind.BISHOP } && others.distinctBy { it.square.isLight }.size == 1
        }

    /** [side] has a queen or rook against a bare king. */
    internal fun isTrivialWin(side: Side): Boolean {
        val (own, theirs) = pieces.map { it.piece }.partition { it.side == side }
        return theirs.all { it.kind == PieceKind.KING } &&
            own.any { it.kind == PieceKind.QUEEN || it.kind == PieceKind.ROOK }
    }

    // endregion

    private data class Step(val file: Int, val rank: Int)

    private companion object {
        val sideways = listOf(-1, 1)
        val straight = listOf(Step(1, 0), Step(-1, 0), Step(0, 1), Step(0, -1))
        val diagonal = listOf(Step(1, 1), Step(1, -1), Step(-1, 1), Step(-1, -1))
        val around = straight + diagonal
        val jumps = listOf(
            Step(1, 2), Step(2, 1), Step(2, -1), Step(1, -2), Step(-1, -2), Step(-2, -1), Step(-2, 1), Step(-1, 2),
        )

        fun parse(fen: String): Board {
            val fields = fen.split(' ').filter(String::isNotEmpty)
            if (fields.size !in 4..6) throw FenException.Malformed("expected 4 to 6 fields")

            val squares = arrayOfNulls<Piece>(64)
            val ranks = fields[0].split('/')
            if (ranks.size != 8) throw FenException.Malformed("expected 8 ranks")
            ranks.forEachIndexed { row, text ->
                var file = 0
                for (character in text) {
                    val skip = character.digitToIntOrNull()
                    val piece = Piece.of(character)
                    if (skip != null && skip in 1..8) {
                        file += skip
                    } else if (piece != null && file < 8) {
                        squares[(7 - row) * 8 + file] = piece
                        file += 1
                    } else {
                        throw FenException.Malformed("unexpected '$character' in rank ${8 - row}")
                    }
                }
                if (file != 8) throw FenException.Malformed("rank ${8 - row} does not have 8 squares")
            }

            val board = Board(
                squares = squares,
                sideToMove = Side.entries.firstOrNull { it.code == fields[1] }
                    ?: throw FenException.Malformed("side to move"),
                castling = CastlingRights.of(fields[2]),
                enPassant = Square.of(fields[3]),
                halfmoveClock = fields.getOrNull(4)?.toIntOrNull() ?: 0,
                fullmoveNumber = maxOf(1, fields.getOrNull(5)?.toIntOrNull() ?: 1),
            )
            val pieces = board.pieces
            if (Side.entries.any { side -> pieces.count { it.piece == Piece(PieceKind.KING, side) } != 1 }) {
                throw FenException.IllegalPosition("each side needs exactly one king")
            }
            if (pieces.any { it.piece.kind == PieceKind.PAWN && (it.square.rank == 0 || it.square.rank == 7) }) {
                throw FenException.IllegalPosition("pawn on the first or last rank")
            }
            if (board.isInCheck(board.sideToMove.opposite)) {
                throw FenException.IllegalPosition("the side not to move is in check")
            }
            return board.withoutUnusableEnPassant()
        }
    }
}

private data class CastlingRights(private val bits: Int) {
    operator fun contains(other: CastlingRights): Boolean = bits and other.bits == other.bits
    operator fun plus(other: CastlingRights) = CastlingRights(bits or other.bits)
    operator fun minus(other: CastlingRights) = CastlingRights(bits and other.bits.inv())

    val fen: String get() = letters.filterValues { it in this }.keys.joinToString("").ifEmpty { "-" }

    companion object {
        val whiteKing = CastlingRights(1)
        val whiteQueen = CastlingRights(2)
        val blackKing = CastlingRights(4)
        val blackQueen = CastlingRights(8)

        /** In the order FEN writes them. */
        private val letters = mapOf('K' to whiteKing, 'Q' to whiteQueen, 'k' to blackKing, 'q' to blackQueen)

        fun kingSide(side: Side) = if (side == Side.WHITE) whiteKing else blackKing
        fun queenSide(side: Side) = if (side == Side.WHITE) whiteQueen else blackQueen

        fun of(fen: String): CastlingRights =
            letters.filterKeys { it in fen }.values.fold(CastlingRights(0), CastlingRights::plus)
    }
}
