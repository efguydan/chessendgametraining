package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.Composer
import me.efedaniel.chessendgames.domain.model.EndgameCategory
import me.efedaniel.chessendgames.domain.model.EndgamePosition
import me.efedaniel.chessendgames.domain.model.EndgameSubcategory
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.PositionCatalog

/** The bundled positions could not be read. */
public class PositionCatalogException internal constructor(cause: Exception) :
    Exception("unreadable positions: ${cause.message}", cause)

/**
 * Reads upstream's position files, and our own with the composers. Upstream may add to its files, but anything
 * unexpected in ours is a mistake.
 *
 * @param endgamesJson The contents of `endgamedatabase.json`.
 * @param matePuzzlesJson The contents of `checkmate.json`.
 * @param composersJson The contents of `composers.json`.
 * @throws PositionCatalogException when one is not in the expected format, or the composer of a position is named that
 * is not in the catalogue.
 */
internal fun parsePositionCatalog(
    endgamesJson: String,
    matePuzzlesJson: String,
    composersJson: String,
): PositionCatalog {
    val json = Json { ignoreUnknownKeys = true }
    try {
        val composers = Json.decodeFromString<ComposersJson>(composersJson).toModel()
        val catalog = PositionCatalog(
            categories = json.decodeFromString<DatabaseJson>(endgamesJson).categories.map { it.toModel(composers) },
            matePuzzles = json.decodeFromString(matePuzzlesJson),
        )
        val positions = catalog.categories.flatMap { it.subcategories }.flatMap { it.games }.map { it.fen }
        val unknown = composers.keys - positions.toSet()
        require(unknown.isEmpty()) { "composers of positions that are not in the catalogue: $unknown" }
        return catalog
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

@Serializable
private class DatabaseJson(val categories: List<CategoryJson>)

@Serializable
private class CategoryJson(val name: String, val subcategories: List<SubcategoryJson>) {
    fun toModel(composers: Map<String, Composer>) =
        EndgameCategory(name, subcategories.map { it.toModel(composers) })
}

@Serializable
private class SubcategoryJson(val name: String, val games: List<PositionJson>) {
    fun toModel(composers: Map<String, Composer>) =
        EndgameSubcategory(name, games.map { it.toModel(composers[it.fen]) })
}

@Serializable
private class PositionJson(val fen: String, val target: TargetJson, val mateIn: Int? = null) {
    fun toModel(composer: Composer?) = EndgamePosition(fen, target.goal, mateIn, composer)
}

@Serializable
private enum class TargetJson(val goal: Goal) {
    @SerialName("checkmate") CHECKMATE(Goal.CHECKMATE),
    @SerialName("draw") DRAW(Goal.DRAW),
}
