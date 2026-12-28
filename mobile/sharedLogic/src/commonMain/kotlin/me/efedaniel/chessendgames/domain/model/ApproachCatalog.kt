package me.efedaniel.chessendgames.domain.model

import kotlin.native.ObjCName

/** Classic lessons that help with the positions of a subcategory. */
public data class LessonLinks(
    /** At least one, in the order to show them. */
    val lessons: List<Lesson>,
    /** What they help with, or where they stop helping. `null` when that needs no words. */
    val note: String?,
)

/** One step of a short lesson. */
public data class ApproachStep(
    /** Comes before the [text]. Either every step of a short lesson has one, or none has. */
    val question: String?,
    val text: String,
    /** The classic lessons that answer the [question]. Empty when there is none. */
    val lessons: List<Lesson>,
)

/** Shows a short lesson on the board. It has the same start, line and marks as a [Lesson]. */
public data class ApproachExample(
    /** For the side to move at the start. */
    val goal: Goal,
    val start: Board,
    /** What to draw on [start], if anything. */
    val startMarks: LessonMarks?,
    val line: List<LessonStep>,
)

/** How to approach the positions of a subcategory. */
public sealed class Approach {

    /** A text of its own, with an example. The same one can serve several subcategories. */
    public data class ShortLesson(
        val id: String,
        val goal: String,
        /** What to do, in order. When they have a question, they are a checklist to go through instead. */
        val steps: List<ApproachStep>,
        /** Starts with "The typical mistake", like that of a [Lesson]. */
        val mistake: String,
        val example: ApproachExample,
        /** Where to read on, if anywhere. The [steps] of a checklist have lessons of their own. */
        val classicLessons: LessonLinks?,
    ) : Approach()

    /** No text, because classic lessons cover it. */
    public data class ClassicLessons(val links: LessonLinks) : Approach()
}

/** What the app has to say about the subcategories of the catalogue. It says nothing about most of them. */
public class ApproachCatalog internal constructor(private val approaches: Map<SubcategoryId, Approach>) {

    /** `null` when there is nothing to say. */
    @ObjCName("approach")
    public operator fun get(@ObjCName("to") id: SubcategoryId): Approach? = approaches[id]
}
