package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.Board
import me.efedaniel.chessendgames.domain.model.EndgamePosition
import me.efedaniel.chessendgames.domain.model.FenException
import me.efedaniel.chessendgames.domain.model.Game
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Lesson
import me.efedaniel.chessendgames.domain.model.LessonArea
import me.efedaniel.chessendgames.domain.model.LessonCatalog
import me.efedaniel.chessendgames.domain.model.LessonGroup
import me.efedaniel.chessendgames.domain.model.LessonMarks
import me.efedaniel.chessendgames.domain.model.LessonPosition
import me.efedaniel.chessendgames.domain.model.LessonStep
import me.efedaniel.chessendgames.domain.model.Square

/** The bundled lessons could not be read. */
public class LessonCatalogException internal constructor(cause: Exception) :
    Exception("unreadable lessons: ${cause.message}", cause)

/**
 * Reads the lessons. The file is our own, so anything unexpected in it is a mistake.
 *
 * @param lessonsJson The contents of `lessons.json`.
 * @throws LessonCatalogException when it is not in the expected format, or a lesson in it cannot be played.
 */
internal fun parseLessonCatalog(lessonsJson: String): LessonCatalog = try {
    Json.decodeFromString<LessonsJson>(lessonsJson).toModel()
} catch (error: IllegalArgumentException) {
    // Also what the JSON reader throws.
    throw LessonCatalogException(error)
}

@Serializable
private class LessonsJson(val version: Int, val groups: List<GroupJson>, val lessons: List<LessonJson>) {
    fun toModel(): LessonCatalog {
        require(version == 1) { "version $version" }
        requireUnique("group", groups.map { it.id })
        requireUnique("lesson", lessons.map { it.id })
        val byGroup = lessons.groupBy { it.group }
        val unknown = byGroup.keys - groups.map { it.id }.toSet()
        require(unknown.isEmpty()) { "unknown groups $unknown" }
        return LessonCatalog(
            groups.map { LessonGroup(it.id, it.name, byGroup[it.id].orEmpty().map(LessonJson::toModel)) },
        )
    }

    private fun requireUnique(what: String, ids: List<String>) {
        val repeated = ids.groupingBy { it }.eachCount().filterValues { it > 1 }.keys
        require(repeated.isEmpty()) { "more than one $what $repeated" }
    }
}

@Serializable
private class GroupJson(val id: String, val name: String)

@Serializable
private class LessonJson(
    val id: String,
    val group: String,
    val name: String,
    val otherNames: List<String>,
    val idea: String,
    val paragraphs: List<String>,
    val mistake: String,
    val positions: List<LessonPositionJson>,
    val line: List<StepJson>,
    val marks: List<MarksJson>,
) {
    fun toModel(): Lesson {
        require(positions.isNotEmpty()) { "no positions in $id" }
        val boards = positions.map { board(it.fen) }
        val marks = marksByStep()
        return Lesson(
            id = id,
            name = name,
            otherNames = otherNames,
            idea = idea,
            paragraphs = paragraphs,
            mistake = mistake,
            positions = positions.map(LessonPositionJson::toModel),
            start = boards.first(),
            startMarks = marks[0],
            line = played(boards.first()).mapIndexed { index, played ->
                LessonStep(played, line[index].note.ifEmpty { null }, marks[index + 1])
            },
        )
    }

    /** Step 0 is the start, and step 1 comes after the first move. */
    private fun marksByStep(): Map<Int, LessonMarks> = buildMap {
        var last = -1
        for (entry in marks) {
            require(last < entry.from && entry.from <= entry.to && entry.to <= line.size) {
                "marks from ${entry.from} to ${entry.to} in $id"
            }
            last = entry.to
            val marks = entry.toModel(id)
            for (step in entry.from..entry.to) put(step, marks)
        }
    }

    private fun board(fen: String): Board = try {
        Board(fen)
    } catch (error: FenException) {
        throw IllegalArgumentException("${error.message} in $id: $fen", error)
    }

    private fun played(start: Board) = line.fold(Game(start)) { game, step ->
        requireNotNull(game.board.move(step.move)?.let(game::playing)) { "no move ${step.move} in $id: ${game.board}" }
    }.history
}

@Serializable
private class LessonPositionJson(
    val fen: String,
    val goal: GoalJson,
    val mateIn: Int? = null,
    val title: String,
    val hint: String,
) {
    fun toModel() = LessonPosition(title, hint, EndgamePosition(fen, goal.goal, mateIn))
}

@Serializable
private class StepJson(val move: String, val note: String)

/** The marks of all steps [from] one [to] another. Squares are written like `b5 c5 d5`. */
@Serializable
private class MarksJson(
    val from: Int,
    val to: Int,
    val area: String? = null,
    val squares: String? = null,
    val arrows: List<String>? = null,
    val spoken: String? = null,
) {
    fun toModel(lesson: String): LessonMarks {
        val where = "in the marks from $from in $lesson"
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

/** As our own files write it. */
@Serializable
internal enum class GoalJson(val goal: Goal) {
    @SerialName("win") WIN(Goal.CHECKMATE),
    @SerialName("draw") DRAW(Goal.DRAW),
}
