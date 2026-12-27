package me.efedaniel.chessendgames.domain.model

/** A position to play out, and what counts as success. */
public data class Challenge(
    val fen: String,
    val goal: Goal,
    /** Known distance to mate from the starting position. */
    val mateIn: Int?,
    /** The mate must be delivered within this many moves. */
    val moveLimit: Int?,
    /** The opponent offers a draw once the player has held the position for a while. Only in lessons. */
    val offersDraw: Boolean = false,
) {
    public constructor(position: EndgamePosition) : this(position.fen, position.goal, position.mateIn, moveLimit = null)

    /** Played like the same position elsewhere, except that a draw can be agreed. */
    public constructor(lessonPosition: LessonPosition) : this(
        fen = lessonPosition.endgame.fen,
        goal = lessonPosition.endgame.goal,
        mateIn = lessonPosition.endgame.mateIn,
        moveLimit = null,
        offersDraw = lessonPosition.endgame.goal == Goal.DRAW,
    )

    /** A puzzle from [PositionCatalog.randomMatePuzzle], to be solved in [mateIn] moves. */
    public constructor(puzzle: String, mateIn: Int) : this(puzzle, Goal.CHECKMATE, mateIn, moveLimit = mateIn)
}
