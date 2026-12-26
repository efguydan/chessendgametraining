package me.efedaniel.chessendgames.domain.model

/** A position to play out, and what counts as success. */
public data class Challenge(
    val fen: String,
    val goal: Goal,
    /** Known distance to mate from the starting position. */
    val mateIn: Int?,
    /** The mate must be delivered within this many moves. */
    val moveLimit: Int?,
) {
    public constructor(position: EndgamePosition) : this(position.fen, position.goal, position.mateIn, moveLimit = null)

    /** A puzzle from [PositionCatalog.randomMatePuzzle], to be solved in [mateIn] moves. */
    public constructor(puzzle: String, mateIn: Int) : this(puzzle, Goal.CHECKMATE, mateIn, moveLimit = mateIn)
}
