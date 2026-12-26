package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.flow.Flow

/** Holds one text that the player's devices share. */
internal interface CloudStore {
    fun read(): String?

    fun write(value: String)

    /** Emits whenever another device's value has arrived, and [read] returns it. */
    val externalChanges: Flow<Unit>
}
