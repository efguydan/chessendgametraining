package me.efedaniel.chessendgames.domain.model

import kotlin.native.ObjCName

public data class LessonPosition(
    val title: String,
    /** Points to the idea without naming the move. Reading it does not count as help. */
    val hint: String,
    val endgame: EndgamePosition,
)

/** A part of the board, given by two opposite corners. */
public data class LessonArea(val corner: Square, val opposite: Square)

/** What to draw on the board to explain a step of the main line. Never empty. */
public data class LessonMarks(
    val area: LessonArea?,
    /** Single squares that matter. */
    val squares: List<Square>,
    /** Ways across the board, each with at least two squares. */
    val arrows: List<List<Square>>,
    /** The marks in words, for a player who does not see them. `null` when the note says the same. */
    val spoken: String?,
)

/** One move of a lesson's main line. */
public data class LessonStep(
    /** Has the board after the move. */
    val played: PlayedMove,
    /** What to say about the move, if anything. */
    val note: String?,
    /** What to draw on the board after the move, if anything. */
    val marks: LessonMarks?,
)

public data class Lesson(
    /** Stays the same when the lesson gets another name or another place. */
    val id: String,
    val name: String,
    /** What else the lesson's subject is called. */
    val otherNames: List<String>,
    /** One sentence for the list of lessons. */
    val idea: String,
    val paragraphs: List<String>,
    /** Belongs after the [paragraphs]. Starts with "The typical mistake". */
    val mistake: String,
    /** At least one. The first is where the main line starts. */
    val positions: List<LessonPosition>,
    /** The board before the first move of [line]. */
    val start: Board,
    /** What to draw on [start], if anything. */
    val startMarks: LessonMarks?,
    val line: List<LessonStep>,
)

public data class LessonGroup(val id: String, val name: String, val lessons: List<Lesson>)

/** Where a position sits in the lessons. */
public data class LessonPositionId(
    /** The [Lesson.id]. */
    val lesson: String,
    val index: Int,
)

/** What to offer once the player has reached the goal of a lesson's position. */
public sealed class NextInLesson {
    public data class Position(val id: LessonPositionId) : NextInLesson()

    /** [nextLesson] is the next one that is not finished yet, or `null` when all are. */
    public data class LessonFinished(val nextLesson: Lesson?) : NextInLesson()

    /** Only the position just played is left, because it was solved with help. The player can try it again. */
    public data object SamePosition : NextInLesson()
}

public class LessonCatalog internal constructor(public val groups: List<LessonGroup>) {

    /** The lessons of all groups, in order. */
    public val lessons: List<Lesson> = groups.flatMap { it.lessons }

    private val lessonsById = lessons.associateBy { it.id }

    /** `null` when there is no such lesson. */
    @ObjCName("lesson")
    public operator fun get(@ObjCName("id") id: String): Lesson? = lessonsById[id]

    /** The id must come from this catalogue. */
    @ObjCName("position")
    public operator fun get(@ObjCName("at") id: LessonPositionId): LessonPosition =
        lessonsById.getValue(id.lesson).positions[id.index]

    /** `null` after the last position of the lesson. */
    @ObjCName("position")
    public fun positionAfter(@ObjCName("after") id: LessonPositionId): LessonPositionId? = neighbour(id, offset = 1)

    /** `null` before the first position of the lesson. */
    @ObjCName("position")
    public fun positionBefore(@ObjCName("before") id: LessonPositionId): LessonPositionId? = neighbour(id, offset = -1)

    /** The first lesson after this one that is not finished, then the ones before it. `null` when there is none. */
    @ObjCName("unfinishedLesson")
    public fun unfinishedLessonAfter(@ObjCName("after") lesson: Lesson, progress: PlayerProgress): Lesson? =
        lessons.startingAfter(lessons.indexOf(lesson)).firstOrNull { !progress.isFinished(it) }

    /**
     * What comes after reaching the goal of a position, with or without help. Its id must come from this catalogue.
     *
     * @param progress The progress now, with the result if it counted.
     * @param wasFinished Whether the lesson was already finished when this attempt began. The player then goes
     * through all of its positions again, in order.
     */
    public fun next(
        @ObjCName("after") id: LessonPositionId,
        progress: PlayerProgress,
        wasFinished: Boolean,
    ): NextInLesson {
        val lesson = lessonsById.getValue(id.lesson)
        if (progress.isFinished(lesson)) {
            val following = if (wasFinished) positionAfter(id) else null
            return following?.let(NextInLesson::Position)
                ?: NextInLesson.LessonFinished(unfinishedLessonAfter(lesson, progress))
        }
        val index = lesson.positions.indices.toList().startingAfter(id.index)
            .firstOrNull { !progress.isSolved(lesson.positions[it].endgame) }
        return if (index == null) NextInLesson.SamePosition else NextInLesson.Position(id.copy(index = index))
    }

    private fun neighbour(id: LessonPositionId, offset: Int): LessonPositionId? =
        id.copy(index = id.index + offset).takeIf { it.index in lessonsById.getValue(id.lesson).positions.indices }

    /** Everything but the element at [index], first what follows it and then what comes before. */
    private fun <T> List<T>.startingAfter(index: Int): List<T> = drop(index + 1) + take(index)
}
