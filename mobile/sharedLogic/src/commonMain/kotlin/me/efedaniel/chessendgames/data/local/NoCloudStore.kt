package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.emptyFlow

/** Stands in where progress must stay on this device. */
internal object NoCloudStore : CloudStore {
    override fun read(): String? = null
    override fun write(value: String) = Unit
    override val externalChanges: Flow<Unit> = emptyFlow()
}
