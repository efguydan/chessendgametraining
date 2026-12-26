package me.efedaniel.chessendgames.domain.model

import kotlin.native.ObjCName

public sealed class Attempt {
    public data object Failed : Attempt()

    /** Goal reached, with the best result so far in half-moves. */
    public data class Solved(val halfMoves: Int) : Attempt()
}

/**
 * The player's results, keyed by FEN so they survive reordering of the catalogue.
 *
 * Merging is order-independent and repeatable, so devices that sync in any order, any number of
 * times, end up with the same progress.
 */
public class PlayerProgress internal constructor(
    /**
     * Goes up on every reset. A higher value wins a merge outright, so old results from another
     * device cannot bring back progress the player cleared.
     */
    internal val generation: Int = 0,
    internal val attempts: Map<String, Attempt> = emptyMap(),
) {
    @ObjCName("attempt")
    public operator fun get(@ObjCName("at") fen: String): Attempt? = attempts[fen]

    @ObjCName("solvedCount")
    public fun solvedCount(@ObjCName("in") subcategory: EndgameSubcategory): Int =
        subcategory.games.count { attempts[it.fen] is Attempt.Solved }

    @ObjCName("solvedCount")
    public fun solvedCount(@ObjCName("in") category: EndgameCategory): Int =
        category.subcategories.sumOf { solvedCount(it) }

    /** Adds a result, keeping the better one when the position was already tried. */
    internal fun recording(attempt: Attempt, fen: String): PlayerProgress {
        val best = better(attempts[fen], attempt)
        return if (best == attempts[fen]) this else PlayerProgress(generation, attempts + (fen to best))
    }

    internal fun reset(): PlayerProgress = PlayerProgress(generation + 1)

    internal fun merged(other: PlayerProgress): PlayerProgress {
        if (generation != other.generation) return if (generation > other.generation) this else other
        return PlayerProgress(
            generation,
            attempts + other.attempts.mapValues { (fen, attempt) -> better(attempts[fen], attempt) },
        )
    }

    override fun equals(other: Any?): Boolean =
        this === other || other is PlayerProgress && generation == other.generation && attempts == other.attempts

    override fun hashCode(): Int = 31 * generation + attempts.hashCode()

    private fun better(current: Attempt?, new: Attempt): Attempt = when {
        current !is Attempt.Solved -> new
        new !is Attempt.Solved -> current
        else -> Attempt.Solved(minOf(current.halfMoves, new.halfMoves))
    }
}
