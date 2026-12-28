package me.efedaniel.chessendgames.domain.model

import kotlin.native.ObjCName

public enum class Goal { CHECKMATE, DRAW }

/** Who composed a position, and when. */
public data class Composer(
    /** Such as "E. Pogosyants" or "V. Platov and M. Platov". */
    val name: String,
    /** `null` when it is not known. */
    val year: Int?,
)

public data class EndgamePosition(
    val fen: String,
    val goal: Goal,
    /** Moves to mate with best play, precalculated from tablebases. Missing when none covers the position. */
    val mateIn: Int?,
    /** Only for positions from the catalogue, and only where it is known. */
    val composer: Composer? = null,
    /** The move to start with, only where the app's engine does not find it by itself. */
    val firstMove: Move? = null,
)

public data class EndgameSubcategory(val name: String, val games: List<EndgamePosition>)

public data class EndgameCategory(val name: String, val subcategories: List<EndgameSubcategory>)

/** Where a position sits in the catalogue. */
public data class PositionId(val category: Int, val subcategory: Int, val index: Int)

public class PositionCatalog internal constructor(
    public val categories: List<EndgameCategory>,
    /** Mate puzzles, where `matePuzzles[n - 1]` holds the mate-in-n positions. */
    internal val matePuzzles: List<List<String>>,
) {
    private val order: List<PositionId> = categories.flatMapIndexed { categoryIndex, category ->
        category.subcategories.flatMapIndexed { subcategoryIndex, subcategory ->
            subcategory.games.indices.map { PositionId(categoryIndex, subcategoryIndex, it) }
        }
    }

    public val count: Int get() = order.size

    @ObjCName("position")
    public operator fun get(@ObjCName("at") id: PositionId): EndgamePosition =
        categories[id.category].subcategories[id.subcategory].games[id.index]

    @ObjCName("position")
    public fun positionAfter(@ObjCName("after") id: PositionId): PositionId? = neighbour(id, offset = 1)

    @ObjCName("position")
    public fun positionBefore(@ObjCName("before") id: PositionId): PositionId? = neighbour(id, offset = -1)

    /** A random position, giving every category and subcategory the same chance regardless of size. */
    public fun randomPosition(): PositionId? {
        val category = categories.indices.randomOrNull() ?: return null
        val subcategory = categories[category].subcategories.indices.randomOrNull() ?: return null
        val index = categories[category].subcategories[subcategory].games.indices.randomOrNull() ?: return null
        return PositionId(category, subcategory, index)
    }

    /** The FEN of a random puzzle with mate in [moves]. */
    public fun randomMatePuzzle(@ObjCName("mateIn") moves: Int): String? =
        matePuzzles.getOrNull(moves - 1)?.randomOrNull()

    private fun neighbour(id: PositionId, offset: Int): PositionId? {
        val current = order.indexOf(id)
        return if (current < 0) null else order.getOrNull(current + offset)
    }
}
