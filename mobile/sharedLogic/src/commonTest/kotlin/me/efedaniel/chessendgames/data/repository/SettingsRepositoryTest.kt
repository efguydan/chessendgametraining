package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.launch
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppTheme
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.testutil.FakeStorage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Duration.Companion.seconds

class SettingsRepositoryTest {
    @Test
    fun doesNotAssumeThatThePlayerWantsToSync() = runTest {
        val storage = FakeStorage(AppSettings(syncsProgress = false), isReadable = false)
        val repository = SavedSettingsRepository(storage, backgroundScope)
        val answers = mutableListOf<Boolean>()
        backgroundScope.launch { repository.syncsProgress.collect { answers += it } }
        repository.setAppearance(AppearanceSettings(theme = AppTheme.PLUM))
        advanceTimeBy(5.seconds)
        assertEquals(emptyList(), answers)

        storage.isReadable = true
        advanceTimeBy(2.seconds)
        assertEquals(listOf(false), answers)
        val expected = AppSettings(appearance = AppearanceSettings(theme = AppTheme.PLUM), syncsProgress = false)
        assertEquals(expected, repository.settings.value)
        assertEquals(expected, storage.saved)

        repository.setSyncsProgress(true)
        runCurrent()
        assertEquals(listOf(false, true), answers)
    }
}
