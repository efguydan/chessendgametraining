package me.efedaniel.chessendgames.persistence

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.preferencesOf
import androidx.datastore.preferences.core.stringPreferencesKey
import kotlinx.coroutines.flow.first
import me.efedaniel.chessendgames.data.local.LocalStorage
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.domain.model.PracticeSettings

internal class DataStoreSettingsStorage(private val dataStore: DataStore<Preferences>) : LocalStorage<AppSettings> {

    override suspend fun load(): AppSettings = dataStore.data.first().toSettings()

    /** Writes only what changed, so a choice this version does not know stays until the player makes another. */
    override suspend fun save(value: AppSettings) {
        dataStore.edit { file ->
            val changes = value.toPreferences().toMutablePreferences()
            for ((key, saved) in file.toSettings().toPreferences().asMap()) {
                if (changes[key] == saved) changes.remove(key)
            }
            file += changes
        }
    }

    private companion object {
        val useTablebase = booleanPreferencesKey("useTablebase")
        val countsRepetition = booleanPreferencesKey("countsRepetition")
        val searchDepth = intPreferencesKey("searchDepth")
        val searchSeconds = intPreferencesKey("searchSeconds")
        val trivialPositions = stringPreferencesKey("trivialPositions")
        val showsMovesToMate = booleanPreferencesKey("showsMovesToMate")
        val allowsPremoves = booleanPreferencesKey("allowsPremoves")
        val theme = stringPreferencesKey("theme")
        val mode = stringPreferencesKey("mode")
        val pieces = stringPreferencesKey("pieces")
        val syncsProgress = booleanPreferencesKey("syncsProgress")

        /** Anything missing or unknown falls back to its own default. */
        fun Preferences.toSettings(): AppSettings {
            val practice = PracticeSettings()
            val appearance = AppearanceSettings()
            return AppSettings(
                practice = PracticeSettings(
                    useTablebase = this[useTablebase] ?: practice.useTablebase,
                    countsRepetition = this[countsRepetition] ?: practice.countsRepetition,
                    searchDepth = this[searchDepth] ?: practice.searchDepth,
                    searchSeconds = this[searchSeconds] ?: practice.searchSeconds,
                    trivialPositions = choice(trivialPositions) ?: practice.trivialPositions,
                    showsMovesToMate = this[showsMovesToMate] ?: practice.showsMovesToMate,
                    allowsPremoves = this[allowsPremoves] ?: practice.allowsPremoves,
                ),
                appearance = AppearanceSettings(
                    theme = choice(theme) ?: appearance.theme,
                    mode = choice(mode) ?: appearance.mode,
                    pieces = choice(pieces) ?: appearance.pieces,
                ),
                syncsProgress = this[syncsProgress] ?: AppSettings().syncsProgress,
            )
        }

        inline fun <reified Choice : Enum<Choice>> Preferences.choice(key: Preferences.Key<String>): Choice? =
            enumValues<Choice>().firstOrNull { it.name == this[key] }

        fun AppSettings.toPreferences(): Preferences = preferencesOf(
            useTablebase to practice.useTablebase,
            countsRepetition to practice.countsRepetition,
            searchDepth to practice.searchDepth,
            searchSeconds to practice.searchSeconds,
            trivialPositions to practice.trivialPositions.name,
            showsMovesToMate to practice.showsMovesToMate,
            allowsPremoves to practice.allowsPremoves,
            theme to appearance.theme.name,
            mode to appearance.mode.name,
            pieces to appearance.pieces.name,
            Companion.syncsProgress to syncsProgress,
        )
    }
}
