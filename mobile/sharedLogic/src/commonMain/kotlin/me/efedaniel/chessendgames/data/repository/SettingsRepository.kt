package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.onStart
import me.efedaniel.chessendgames.data.local.LocalStorage
import me.efedaniel.chessendgames.data.local.SavedState
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import kotlin.native.ObjCName

/** The player's choices on this device. Changes show in [settings] at once and are saved in the background. */
public interface SettingsRepository {
    public val settings: StateFlow<AppSettings>

    public fun setPractice(@ObjCName(swiftName = "_") practice: PracticeSettings)

    public fun setAppearance(@ObjCName(swiftName = "_") appearance: AppearanceSettings)

    public fun setSyncsProgress(@ObjCName(swiftName = "_") syncsProgress: Boolean)
}

internal class SavedSettingsRepository(
    storage: LocalStorage<AppSettings>,
    scope: CoroutineScope,
) : SettingsRepository {

    private val saved = SavedState(AppSettings(), storage, scope)
    override val settings: StateFlow<AppSettings> = saved.value

    /** Whether the player wants to sync. Says nothing until their choice has been read, rather than assume one. */
    val syncsProgress: Flow<Boolean> =
        settings.onStart { saved.awaitReading() }.map { it.syncsProgress }.distinctUntilChanged()

    override fun setPractice(practice: PracticeSettings) {
        saved.update { it.copy(practice = practice) }
    }

    override fun setAppearance(appearance: AppearanceSettings) {
        saved.update { it.copy(appearance = appearance) }
    }

    override fun setSyncsProgress(syncsProgress: Boolean) {
        saved.update { it.copy(syncsProgress = syncsProgress) }
    }
}
