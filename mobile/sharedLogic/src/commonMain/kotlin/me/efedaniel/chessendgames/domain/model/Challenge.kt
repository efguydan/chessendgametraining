package me.efedaniel.chessendgames.domain.model

/** A position to play out, and what counts as success. */
public data class Challenge(
    val fen: String,
    val goal: Goal,
    /** Known distance to mate from the starting position. */
    val mateIn: Int?,
    /** The mate must be delivered within this many moves. */
    val moveLimit: Int?,
    /** What help suggests at the start instead of asking the engine. */
    val firstMove: Move?,
) {
    public constructor(fen: String, goal: Goal, mateIn: Int?, moveLimit: Int?) :
        this(fen, goal, mateIn, moveLimit, firstMove = null)

    public constructor(position: EndgamePosition) :
        this(position.fen, position.goal, position.mateIn, moveLimit = null, position.firstMove)

    /** A puzzle from [PositionCatalog.randomMatePuzzle], to be solved in [mateIn] moves. */
    public constructor(puzzle: String, mateIn: Int) : this(puzzle, Goal.CHECKMATE, mateIn, moveLimit = mateIn)
}
