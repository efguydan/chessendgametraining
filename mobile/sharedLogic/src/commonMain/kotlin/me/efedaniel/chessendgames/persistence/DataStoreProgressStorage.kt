package me.efedaniel.chessendgames.persistence

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.stringPreferencesKey
import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.data.local.ProgressStorage
import me.efedaniel.chessendgames.domain.model.PlayerProgress

internal class DataStoreProgressStorage(private val dataStore: DataStore<Preferences>) : ProgressStorage {

    override fun load(): PlayerProgress =
        dataStore.readBlocking()[progressKey]?.let(ProgressCodec::decode) ?: PlayerProgress()

    override suspend fun save(progress: PlayerProgress) {
        dataStore.save { it[progressKey] = ProgressCodec.encode(progress) }
    }

    private companion object {
        val progressKey = stringPreferencesKey("progress")
    }
}
