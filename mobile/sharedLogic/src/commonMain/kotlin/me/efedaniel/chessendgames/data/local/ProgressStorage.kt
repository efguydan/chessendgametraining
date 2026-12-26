package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.flow.Flow
import me.efedaniel.chessendgames.domain.model.PlayerProgress

/** Keeps the player's progress on this device. */
internal interface ProgressStorage {
    /** Blocks until the saved progress is read, so the first screen already shows it. */
    fun load(): PlayerProgress

    suspend fun save(progress: PlayerProgress)
}

/** Holds one text that the player's devices share. */
internal interface CloudStore {
    fun read(): String?

    fun write(value: String)

    /** Emits whenever another device's value has arrived, and [read] returns it. */
    val externalChanges: Flow<Unit>
}
