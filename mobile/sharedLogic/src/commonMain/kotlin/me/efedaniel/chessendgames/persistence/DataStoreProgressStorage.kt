package me.efedaniel.chessendgames.persistence

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import kotlinx.coroutines.flow.first
import me.efedaniel.chessendgames.data.local.LocalStorage
import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.domain.model.PlayerProgress

internal class DataStoreProgressStorage(private val dataStore: DataStore<Preferences>) : LocalStorage<PlayerProgress> {

    override suspend fun load(): PlayerProgress =
        dataStore.data.first()[progressKey]?.let(ProgressCodec::decode) ?: PlayerProgress.startNew()

    override suspend fun save(value: PlayerProgress) {
        dataStore.edit { file ->
            // Text this version cannot read may be worth rescuing one day.
            file[progressKey]?.let { if (ProgressCodec.decode(it) == null) file[unreadableKey] = it }
            file[progressKey] = ProgressCodec.encode(value)
        }
    }

    private companion object {
        val progressKey = stringPreferencesKey("progress")
        val unreadableKey = stringPreferencesKey("unreadableProgress")
    }
}
