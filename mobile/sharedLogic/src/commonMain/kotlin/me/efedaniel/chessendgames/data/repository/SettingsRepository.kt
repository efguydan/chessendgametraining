package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.flow.StateFlow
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
