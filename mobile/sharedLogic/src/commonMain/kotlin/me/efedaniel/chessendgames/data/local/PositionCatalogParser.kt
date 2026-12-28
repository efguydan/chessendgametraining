package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.Board
import me.efedaniel.chessendgames.domain.model.Composer
import me.efedaniel.chessendgames.domain.model.EndgameCategory
import me.efedaniel.chessendgames.domain.model.EndgamePosition
import me.efedaniel.chessendgames.domain.model.EndgameSubcategory
import me.efedaniel.chessendgames.domain.model.FenException
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.PositionCatalog

/** The bundled positions could not be read. */
public class PositionCatalogException internal constructor(cause: Exception) :
    Exception("unreadable positions: ${cause.message}", cause)

/**
 * Reads upstream's position files, and our own with the composers and the corrections. Upstream may add to its files,
 * but anything unexpected in ours is a mistake.
 *
 * The catalogue has the corrected positions only. Both of our files name a position by the FEN it has upstream.
 *
 * @param endgamesJson The contents of `endgamedatabase.json`.
 * @param matePuzzlesJson The contents of `checkmate.json`.
 * @param composersJson The contents of `composers.json`.
 * @param correctionsJson The contents of `corrections.json`.
 * @throws PositionCatalogException when one is not in the expected format, or one of ours is about a position that is
 * not in upstream's file, or a correction changes nothing.
 */
internal fun parsePositionCatalog(
    endgamesJson: String,
    matePuzzlesJson: String,
    composersJson: String,
    correctionsJson: String,
): PositionCatalog {
    val json = Json { ignoreUnknownKeys = true }
    try {
        val database = json.decodeFromString<DatabaseJson>(endgamesJson)
        val composers = Json.decodeFromString<ComposersJson>(composersJson).toModel()
        val corrections = Json.decodeFromString<CorrectionsJson>(correctionsJson).checked()
        val positions = database.categories.flatMap { it.subcategories }.flatMap { it.games }.map { it.fen }.toSet()
        for ((what, fens) in listOf("composers" to composers.keys, "corrections" to corrections.keys)) {
            val unknown = fens - positions
            require(unknown.isEmpty()) { "$what of positions that are not in the catalogue: $unknown" }
        }
        return PositionCatalog(
            categories = database.categories.map { it.toModel(composers, corrections) },
            matePuzzles = json.decodeFromString(matePuzzlesJson),
        )
    } catch (error: IllegalArgumentException) {
        // Also what the JSON reader throws.
        throw PositionCatalogException(error)
    }
}

/** By FEN. */
@Serializable
private class ComposersJson(val version: Int, val composers: Map<String, ComposerJson>) {
    fun toModel(): Map<String, Composer> {
        require(version == 1) { "composers of version $version" }
        return composers.mapValues { (fen, composer) -> composer.toModel(fen) }
    }
}

@Serializable
private class ComposerJson(val name: String, val year: Int? = null) {
    fun toModel(fen: String): Composer {
        require(name.isNotEmpty() && name == name.trim()) { "no composer's name \"$name\" for $fen" }
        require(year == null || year in 1000..2999) { "no year $year for $fen" }
        return Composer(name, year)
    }
}

/** By FEN. */
@Serializable
private class CorrectionsJson(val version: Int, val corrections: Map<String, CorrectionJson>) {
    fun checked(): Map<String, CorrectionJson> {
        require(version == 1) { "corrections of version $version" }
        for ((fen, correction) in corrections) correction.check(fen)
        return corrections
    }
}

/**
 * Hides a position, or gives it another goal or an en passant square. A position that is not hidden can have a first
 * move, with or without another correction. The reason is for people who read the file.
 */
@Serializable
private class CorrectionJson(
    val hide: Boolean = false,
    val goal: GoalJson? = null,
    val fen: String? = null,
    val mateIn: Int? = null,
    /** In standard notation. */
    val firstMove: String? = null,
    val reason: String,
) {
    fun check(original: String) {
        val count = listOf(hide, goal != null, fen != null).count { it }
        require(count == 1 || count == 0 && firstMove != null) { "not one correction for $original" }
        require(reason.isNotBlank()) { "no reason to correct $original" }
        require(count == 1 && !hide || mateIn == null) { "moves to mate for $original, which has no new goal" }
        require(!hide || firstMove == null) { "a first move for $original, which is hidden" }
        fen?.let { checkEnPassant(original, it) }
    }

    private fun checkEnPassant(original: String, fen: String) {
        val fields = fen.split(' ')
        val without = fields.mapIndexed { index, field -> if (index == EN_PASSANT_FIELD) "-" else field }
        require(without.joinToString(" ") == original) { "more than an en passant square is new in $fen" }
        val board = try {
            Board(fen)
        } catch (error: FenException) {
            throw IllegalArgumentException("${error.message}: $fen", error)
        }
        require(board.doubleStep != null) { "no pawn can have made the step for en passant in $fen" }
    }

    /** `null` when the position is hidden. Upstream's moves to mate belong to what was wrong. */
    fun applied(position: EndgamePosition): EndgamePosition? {
        if (hide) return null
        require(goal?.goal != position.goal) { "the same goal for ${position.fen}" }
        val hasNewGoal = goal != null || fen != null
        return position.copy(
            fen = fen ?: position.fen,
            goal = goal?.goal ?: position.goal,
            mateIn = if (hasNewGoal) mateIn else position.mateIn,
            firstMove = firstMove?.let { move ->
                requireNotNull(Board(fen ?: position.fen).move(move)) { "no move $move in ${position.fen}" }
            },
        )
    }

    private companion object {
        const val EN_PASSANT_FIELD = 3
    }
}

@Serializable
private class DatabaseJson(val categories: List<CategoryJson>)

@Serializable
private class CategoryJson(val name: String, val subcategories: List<SubcategoryJson>) {
    /** Without the subcategories that have no position left. */
    fun toModel(composers: Map<String, Composer>, corrections: Map<String, CorrectionJson>) =
        EndgameCategory(name, subcategories.map { it.toModel(composers, corrections) }.filter { it.games.isNotEmpty() })
}

@Serializable
private class SubcategoryJson(val name: String, val games: List<PositionJson>) {
    fun toModel(composers: Map<String, Composer>, corrections: Map<String, CorrectionJson>) =
        EndgameSubcategory(name, games.mapNotNull { it.toModel(composers[it.fen], corrections[it.fen]) })
}

@Serializable
private class PositionJson(val fen: String, val target: TargetJson, val mateIn: Int? = null) {
    fun toModel(composer: Composer?, correction: CorrectionJson?): EndgamePosition? {
        val position = EndgamePosition(fen, target.goal, mateIn, composer)
        return if (correction == null) position else correction.applied(position)
    }
}

/** As upstream writes it. */
@Serializable
private enum class TargetJson(val goal: Goal) {
    @SerialName("checkmate") CHECKMATE(Goal.CHECKMATE),
    @SerialName("draw") DRAW(Goal.DRAW),
}
