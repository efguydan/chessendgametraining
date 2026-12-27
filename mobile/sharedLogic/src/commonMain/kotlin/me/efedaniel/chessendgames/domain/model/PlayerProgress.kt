package me.efedaniel.chessendgames.domain.model

import kotlin.native.ObjCName
import kotlin.uuid.Uuid

public sealed class Attempt {
    public data object Failed : Attempt()

    /** Goal reached, with the best result so far in half-moves. */
    public data class Solved(val halfMoves: Int) : Attempt()
}

/**
 * The player's results, keyed by FEN so they survive reordering of the catalogue.
 *
 * Devices share progress by [joining] it, in any order and any number of times, and end up with the same.
 */
public class PlayerProgress internal constructor(
    /**
     * Goes up on every reset that is meant for all devices. Within one [lineage] a higher value wins outright, so
     * old results from another device cannot bring back progress the player cleared.
     */
    internal val generation: Int = 0,
    internal val attempts: Map<String, Attempt> = emptyMap(),
    /**
     * A random name for the shared progress this belongs to. Every device starts its own, and takes over the one in
     * the cloud when it first syncs. It tells a device that missed a reset from one that was never part of it, whose
     * results the reset cannot have been about.
     */
    internal val lineage: String = "",
) {
    @ObjCName("attempt")
    public operator fun get(@ObjCName("at") fen: String): Attempt? = attempts[fen]

    /**
     * Every position solved, in the catalogue and in lessons. One that is in both counts once. A result stays when its
     * position is gone, for example because it is hidden now, but it does not count.
     */
    @ObjCName("solvedCount")
    public fun solvedCount(@ObjCName("in") catalog: PositionCatalog, @ObjCName("and") lessons: LessonCatalog): Int {
        val endgames = catalog.categories.flatMap { it.subcategories }.flatMap { it.games } +
            lessons.lessons.flatMap { it.positions }.map { it.endgame }
        return endgames.distinctBy { it.fen }.count(::isSolved)
    }

    @ObjCName("solvedCount")
    public fun solvedCount(@ObjCName("in") subcategory: EndgameSubcategory): Int = subcategory.games.count(::isSolved)

    @ObjCName("solvedCount")
    public fun solvedCount(@ObjCName("in") category: EndgameCategory): Int =
        category.subcategories.sumOf { solvedCount(it) }

    @ObjCName("solvedCount")
    public fun solvedCount(@ObjCName("in") lesson: Lesson): Int = lesson.positions.count { isSolved(it.endgame) }

    /** Every position of the lesson is solved. */
    public fun isFinished(@ObjCName(swiftName = "_") lesson: Lesson): Boolean =
        lesson.positions.all { isSolved(it.endgame) }

    public fun finishedCount(@ObjCName("in") lessons: LessonCatalog): Int = lessons.lessons.count(::isFinished)

    /** Where to begin or carry on with a lesson. `null` when it is finished. */
    public fun firstUnsolvedPosition(@ObjCName("in") lesson: Lesson): LessonPositionId? =
        lesson.positions.indexOfFirst { !isSolved(it.endgame) }.takeIf { it >= 0 }?.let { LessonPositionId(lesson.id, it) }

    internal fun isSolved(position: EndgamePosition): Boolean = attempts[position.fen] is Attempt.Solved

    /** Adds a result, keeping the better one when the position was already tried. */
    internal fun recording(attempt: Attempt, fen: String): PlayerProgress {
        val best = better(attempts[fen], attempt)
        return if (best == attempts[fen]) this else PlayerProgress(generation, attempts + (fen to best), lineage)
    }

    /** Removes every result, for all of the player's devices or only for this one. */
    internal fun cleared(onEveryDevice: Boolean): PlayerProgress =
        PlayerProgress(if (onEveryDevice) generation + 1 else generation, emptyMap(), lineage)

    /** What a device with this progress should have after seeing what is [shared] in the cloud. */
    internal fun joining(shared: PlayerProgress): PlayerProgress = when {
        lineage == shared.lineage && generation > shared.generation -> this
        lineage == shared.lineage && generation < shared.generation -> shared
        else -> PlayerProgress(
            shared.generation,
            attempts + shared.attempts.mapValues { (fen, attempt) -> better(attempts[fen], attempt) },
            shared.lineage,
        )
    }

    override fun equals(other: Any?): Boolean = this === other || other is PlayerProgress &&
        generation == other.generation && lineage == other.lineage && attempts == other.attempts

    override fun hashCode(): Int = 31 * (31 * generation + lineage.hashCode()) + attempts.hashCode()

    private fun better(current: Attempt?, new: Attempt): Attempt = when {
        current !is Attempt.Solved -> new
        new !is Attempt.Solved -> current
        else -> Attempt.Solved(minOf(current.halfMoves, new.halfMoves))
    }

    internal companion object {
        /** For a device that has nothing saved. */
        fun startNew(): PlayerProgress = PlayerProgress(lineage = Uuid.random().toHexString().take(12))
    }
}
