package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.Approach
import me.efedaniel.chessendgames.domain.model.ApproachCatalog
import me.efedaniel.chessendgames.domain.model.ApproachExample
import me.efedaniel.chessendgames.domain.model.ApproachStep
import me.efedaniel.chessendgames.domain.model.Lesson
import me.efedaniel.chessendgames.domain.model.LessonCatalog
import me.efedaniel.chessendgames.domain.model.LessonLinks
import me.efedaniel.chessendgames.domain.model.PositionCatalog
import me.efedaniel.chessendgames.domain.model.SubcategoryId

/** The bundled approaches could not be read. */
public class ApproachCatalogException internal constructor(cause: Exception) :
    Exception("unreadable approaches: ${cause.message}", cause)

/**
 * Reads how to approach the subcategories. The file is our own, so anything unexpected in it is a mistake.
 *
 * @param approachesJson The contents of `approaches.json`.
 * @param positions Has every subcategory that the file names. They go by their names, because upstream has nothing else
 * for them, so one that upstream renames or removes is noticed here.
 * @param lessons Has every classic lesson that the file names.
 * @throws ApproachCatalogException when it is not in the expected format, names something that does not exist, or has
 * an example that cannot be played.
 */
internal fun parseApproachCatalog(
    approachesJson: String,
    positions: PositionCatalog,
    lessons: LessonCatalog,
): ApproachCatalog = try {
    Json.decodeFromString<ApproachesJson>(approachesJson).toModel(positions, lessons)
} catch (error: IllegalArgumentException) {
    // Also what the JSON reader throws.
    throw ApproachCatalogException(error)
}

/** The names of subcategories, by the name of their category. */
private typealias Subcategories = Map<String, List<String>>

@Serializable
private class ApproachesJson(
    val version: Int,
    val shortLessons: List<ShortLessonJson>,
    val classicLessons: List<ClassicLessonsJson>,
) {
    fun toModel(positions: PositionCatalog, lessons: LessonCatalog): ApproachCatalog {
        require(version == 1) { "version $version" }
        val ids = shortLessons.map { it.id }
        require(ids.distinct() == ids) { "a short lesson twice in $ids" }
        val approaches = shortLessons.map { it.subcategories to it.toModel(lessons) } +
            classicLessons.map { it.subcategories to it.toModel(lessons) }
        return ApproachCatalog(
            buildMap {
                for ((subcategories, approach) in approaches) {
                    for (id in subcategories.ids(positions)) {
                        require(put(id, approach) == null) { "more than one approach to ${positions[id].name}" }
                    }
                }
            },
        )
    }

    private fun Subcategories.ids(positions: PositionCatalog): List<SubcategoryId> = flatMap { (category, names) ->
        require(names.isNotEmpty()) { "no subcategories of $category" }
        names.map {
            requireNotNull(positions.subcategoryId(category, it)) { "no subcategory $it in $category" }
        }
    }.also { require(it.isNotEmpty()) { "an approach to nothing" } }
}

@Serializable
private class ShortLessonJson(
    val id: String,
    val subcategories: Subcategories,
    val goal: String,
    val plan: List<String>? = null,
    val questions: List<QuestionJson>? = null,
    val mistake: String,
    val example: ExampleJson,
    val classicLessons: LinksJson? = null,
) {
    fun toModel(lessons: LessonCatalog): Approach.ShortLesson {
        require((plan == null) != (questions == null)) { "not either a plan or questions in $id" }
        val steps = plan?.map { ApproachStep(question = null, it, lessons = emptyList()) }
            ?: questions.orEmpty().map { ApproachStep(it.question, it.text, lessons.named(it.lessons, id)) }
        require(steps.isNotEmpty()) { "no steps in $id" }
        return Approach.ShortLesson(
            id = id,
            goal = goal,
            steps = steps,
            mistake = mistake,
            example = example.toModel(id),
            classicLessons = classicLessons?.toModel(lessons, id),
        )
    }
}

@Serializable
private class QuestionJson(val question: String, val text: String, val lessons: List<String>)

@Serializable
private class ExampleJson(val fen: String, val goal: GoalJson, val line: List<StepJson>, val marks: List<MarksJson>) {
    fun toModel(owner: String): ApproachExample {
        val line = MainLine(board(fen, owner), line, marks, owner)
        return ApproachExample(goal.goal, line.start, line.startMarks, line.steps)
    }
}

@Serializable
private class LinksJson(val lessons: List<String>, val note: String? = null) {
    fun toModel(catalog: LessonCatalog, owner: String): LessonLinks {
        require(note?.isBlank() != true) { "an empty note in $owner" }
        return LessonLinks(catalog.named(lessons, owner), note)
    }
}

/** The subcategories that need no text. */
@Serializable
private class ClassicLessonsJson(
    val subcategories: Subcategories,
    val lessons: List<String>,
    val note: String? = null,
) {
    fun toModel(catalog: LessonCatalog) =
        Approach.ClassicLessons(LinksJson(lessons, note).toModel(catalog, owner = "$subcategories"))
}

private fun LessonCatalog.named(ids: List<String>, owner: String): List<Lesson> {
    require(ids.isNotEmpty() && ids.distinct() == ids) { "no lessons, or one twice in $owner" }
    return ids.map { requireNotNull(this[it]) { "no lesson $it in $owner" } }
}
