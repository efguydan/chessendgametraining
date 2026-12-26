package me.efedaniel.chessendgames.persistence

import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import me.efedaniel.chessendgames.data.repository.SettingsRepository
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.domain.model.PracticeSettings

internal class DataStoreSettingsRepository(
    dataStore: DataStore<Preferences>,
    scope: CoroutineScope,
) : SettingsRepository {

    private val _settings = MutableStateFlow(dataStore.readBlocking().toSettings())
    override val settings: StateFlow<AppSettings> = _settings.asStateFlow()

    init {
        val saved = _settings.value
        scope.launch {
            _settings.dropWhile { it == saved }.collect { settings -> dataStore.save { it.put(settings) } }
        }
    }

    override fun setPractice(practice: PracticeSettings) {
        _settings.update { it.copy(practice = practice) }
    }

    override fun setAppearance(appearance: AppearanceSettings) {
        _settings.update { it.copy(appearance = appearance) }
    }

    override fun setSyncsProgress(syncsProgress: Boolean) {
        _settings.update { it.copy(syncsProgress = syncsProgress) }
    }

    private companion object {
        val useTablebase = booleanPreferencesKey("useTablebase")
        val countsRepetition = booleanPreferencesKey("countsRepetition")
        val searchDepth = intPreferencesKey("searchDepth")
        val searchSeconds = intPreferencesKey("searchSeconds")
        val trivialPositions = stringPreferencesKey("trivialPositions")
        val showsMovesToMate = booleanPreferencesKey("showsMovesToMate")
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

        fun MutablePreferences.put(settings: AppSettings) {
            this[useTablebase] = settings.practice.useTablebase
            this[countsRepetition] = settings.practice.countsRepetition
            this[searchDepth] = settings.practice.searchDepth
            this[searchSeconds] = settings.practice.searchSeconds
            this[trivialPositions] = settings.practice.trivialPositions.name
            this[showsMovesToMate] = settings.practice.showsMovesToMate
            this[theme] = settings.appearance.theme.name
            this[mode] = settings.appearance.mode.name
            this[pieces] = settings.appearance.pieces.name
            this[syncsProgress] = settings.syncsProgress
        }
    }
}
