package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.Serializable
import me.efedaniel.chessendgames.domain.model.Board
import me.efedaniel.chessendgames.domain.model.FenException
import me.efedaniel.chessendgames.domain.model.Game
import me.efedaniel.chessendgames.domain.model.LessonArea
import me.efedaniel.chessendgames.domain.model.LessonMarks
import me.efedaniel.chessendgames.domain.model.LessonStep
import me.efedaniel.chessendgames.domain.model.Square

/**
 * A line of moves with its notes and marks, played out. Classic and short lessons write it in the same way.
 *
 * @param owner The lesson it belongs to, for the message about a mistake.
 * @throws IllegalArgumentException when it cannot be played, or its marks do not fit.
 */
internal class MainLine(val start: Board, line: List<StepJson>, marks: List<MarksJson>, owner: String) {
    val startMarks: LessonMarks?
    val steps: List<LessonStep>

    init {
        // Step 0 is the start, and step 1 comes after the first move.
        val byStep = mutableMapOf<Int, LessonMarks>()
        var last = -1
        for (entry in marks) {
            require(last < entry.from && entry.from <= entry.to && entry.to <= line.size) {
                "marks from ${entry.from} to ${entry.to} in $owner"
            }
            last = entry.to
            val model = entry.toModel(owner)
            for (step in entry.from..entry.to) byStep[step] = model
        }
        val played = line.fold(Game(start)) { game, step ->
            requireNotNull(game.board.move(step.move)?.let(game::playing)) {
                "no move ${step.move} in $owner: ${game.board}"
            }
        }.history
        startMarks = byStep[0]
        steps = played.mapIndexed { index, move ->
            LessonStep(move, line[index].note.ifEmpty { null }, byStep[index + 1])
        }
    }
}

/** @throws IllegalArgumentException when there is no such position. */
internal fun board(fen: String, owner: String): Board = try {
    Board(fen)
} catch (error: FenException) {
    throw IllegalArgumentException("${error.message} in $owner: $fen", error)
}

@Serializable
internal class StepJson(val move: String, val note: String)

/** The marks of all steps [from] one [to] another. Squares are written like `b5 c5 d5`. */
@Serializable
internal class MarksJson(
    val from: Int,
    val to: Int,
    val area: String? = null,
    val squares: String? = null,
    val arrows: List<String>? = null,
    val spoken: String? = null,
) {
    fun toModel(owner: String): LessonMarks {
        val where = "in the marks from $from in $owner"
        require(listOfNotNull(area, squares, arrows).size in 1..2) { "not one or two kinds $where" }
        require(arrows?.isEmpty() != true && spoken?.isBlank() != true) { "something empty $where" }

        fun squares(names: String) = names.split(" ").map { requireNotNull(Square.of(it)) { "no square $it $where" } }
        return LessonMarks(
            area = area?.let(::squares)?.let { corners ->
                require(corners.size == 2) { "no area $area $where" }
                LessonArea(corners[0], corners[1])
            },
            squares = squares?.let(::squares).orEmpty().also {
                require(it.distinct() == it) { "a square twice $where" }
            },
            arrows = arrows.orEmpty().map(::squares).onEach { way ->
                require(way.size > 1 && way.zipWithNext().all { (from, to) -> from != to }) { "no way $way $where" }
            }.also {
                require(it.distinct() == it) { "an arrow twice $where" }
            },
            spoken = spoken,
        )
    }
}
