package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.EndgamePosition
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Lesson
import me.efedaniel.chessendgames.domain.model.LessonCatalog
import me.efedaniel.chessendgames.domain.model.LessonGroup
import me.efedaniel.chessendgames.domain.model.LessonPosition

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
        val boards = positions.map { board(it.fen, id) }
        val line = MainLine(boards.first(), line, marks, owner = id)
        return Lesson(
            id = id,
            name = name,
            otherNames = otherNames,
            idea = idea,
            paragraphs = paragraphs,
            mistake = mistake,
            positions = positions.map(LessonPositionJson::toModel),
            start = line.start,
            startMarks = line.startMarks,
            line = line.steps,
        )
    }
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

/** As our own files write it. */
@Serializable
internal enum class GoalJson(val goal: Goal) {
    @SerialName("win") WIN(Goal.CHECKMATE),
    @SerialName("draw") DRAW(Goal.DRAW),
}
