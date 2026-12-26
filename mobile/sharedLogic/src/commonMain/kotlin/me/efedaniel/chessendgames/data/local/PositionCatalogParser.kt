package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.EndgameCategory
import me.efedaniel.chessendgames.domain.model.EndgamePosition
import me.efedaniel.chessendgames.domain.model.EndgameSubcategory
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.PositionCatalog

/** The bundled positions could not be read. */
public class PositionCatalogException internal constructor(cause: Exception) :
    Exception("unreadable positions: ${cause.message}", cause)

/**
 * Reads upstream's position files.
 *
 * @param endgamesJson The contents of `endgamedatabase.json`.
 * @param matePuzzlesJson The contents of `checkmate.json`.
 * @throws PositionCatalogException when either is not in the expected format.
 */
internal fun parsePositionCatalog(endgamesJson: String, matePuzzlesJson: String): PositionCatalog {
    val json = Json { ignoreUnknownKeys = true }
    try {
        return PositionCatalog(
            categories = json.decodeFromString<DatabaseJson>(endgamesJson).categories.map(CategoryJson::toModel),
            matePuzzles = json.decodeFromString(matePuzzlesJson),
        )
    } catch (error: SerializationException) {
        throw PositionCatalogException(error)
    }
}

@Serializable
private class DatabaseJson(val categories: List<CategoryJson>)

@Serializable
private class CategoryJson(val name: String, val subcategories: List<SubcategoryJson>) {
    fun toModel() = EndgameCategory(name, subcategories.map(SubcategoryJson::toModel))
}

@Serializable
private class SubcategoryJson(val name: String, val games: List<PositionJson>) {
    fun toModel() = EndgameSubcategory(name, games.map(PositionJson::toModel))
}

@Serializable
private class PositionJson(val fen: String, val target: TargetJson, val mateIn: Int? = null) {
    fun toModel() = EndgamePosition(fen, target.goal, mateIn)
}

@Serializable
private enum class TargetJson(val goal: Goal) {
    @SerialName("checkmate") CHECKMATE(Goal.CHECKMATE),
    @SerialName("draw") DRAW(Goal.DRAW),
}
