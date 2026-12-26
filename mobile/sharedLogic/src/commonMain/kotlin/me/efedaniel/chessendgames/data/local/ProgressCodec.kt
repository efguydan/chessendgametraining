package me.efedaniel.chessendgames.data.local

import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PlayerProgress

/**
 * Stores progress compactly as `{"generation": 0, "results": {"<fen>": -1 | halfMoves}, "lineage": "1f0c…"}`, because
 * iCloud's key-value store allows 1 MB in total. The first builds had no lineage, and theirs reads as an empty one.
 */
internal object ProgressCodec {
    @Serializable
    private class Stored(val generation: Int, val results: Map<String, Int>, val lineage: String = "")

    fun encode(progress: PlayerProgress): String = Json.encodeToString(
        Stored(
            progress.generation,
            progress.attempts.mapValues { (_, attempt) ->
                when (attempt) {
                    is Attempt.Solved -> attempt.halfMoves
                    Attempt.Failed -> -1
                }
            },
            progress.lineage,
        ),
    )

    /**
     * Returns `null` when [text] is not saved progress as this version knows it. That includes fields it does not
     * know: reading past them and saving again would lose them.
     */
    fun decode(text: String): PlayerProgress? = try {
        val stored = Json.decodeFromString<Stored>(text)
        PlayerProgress(
            stored.generation,
            stored.results.mapValues { (_, value) -> if (value > 0) Attempt.Solved(value) else Attempt.Failed },
            stored.lineage,
        )
    } catch (_: SerializationException) {
        null
    }
}
