package me.efedaniel.chessendgames.persistence

import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.job
import kotlinx.coroutines.runBlocking
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppTheme
import me.efedaniel.chessendgames.domain.model.AppearanceMode
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PieceStyle
import me.efedaniel.chessendgames.domain.model.PlayerProgress
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import okio.Path.Companion.toPath
import okio.fakefilesystem.FakeFileSystem
import kotlin.test.Test
import kotlin.test.assertEquals

/** Runs on real threads, because the first read blocks. */
class PreferencesTest {
    private val fileSystem = FakeFileSystem()
    private val directory = "/not/there/yet".toPath()

    /** Opens the files as one run of the app would. DataStore lets go of them when the run's scope has ended. */
    private fun <T> run(block: suspend CoroutineScope.(PreferencesFiles) -> T): T = runBlocking {
        val scope = CoroutineScope(Dispatchers.Default + Job())
        try {
            scope.block(PreferencesFiles(fileSystem, scope) { directory })
        } finally {
            scope.coroutineContext.job.cancelAndJoin()
        }
    }

    /** Every setting differs from its default. */
    private val changed = AppSettings(
        practice = PracticeSettings(
            useTablebase = false,
            countsRepetition = false,
            searchDepth = 12,
            searchSeconds = 3,
            trivialPositions = TrivialPositions.PLAY_ON,
            showsMovesToMate = true,
        ),
        appearance = AppearanceSettings(AppTheme.PLUM, AppearanceMode.DARK, PieceStyle.CLASSIC),
        syncsProgress = false,
    )

    private fun saveChangedSettings() = run { files ->
        val store = files.open("settings")
        val repository = DataStoreSettingsRepository(store, this)
        assertEquals(AppSettings(), repository.settings.value)
        repository.setPractice(changed.practice)
        repository.setAppearance(changed.appearance)
        repository.setSyncsProgress(changed.syncsProgress)
        assertEquals(changed, repository.settings.value)
        // Saving happens in the background, so wait until the last of the changes is there.
        store.data.first { it[booleanPreferencesKey("syncsProgress")] == false }
    }

    private fun savedSettings(): AppSettings =
        run { files -> DataStoreSettingsRepository(files.open("settings"), this).settings.value }

    @Test
    fun settingsSurviveARestart() {
        saveChangedSettings()
        assertEquals(changed, savedSettings())
    }

    @Test
    fun unknownChoiceFallsBackToItsDefaultAlone() {
        saveChangedSettings()
        run { files -> files.open("settings").edit { it[stringPreferencesKey("theme")] = "FROM_A_NEWER_VERSION" } }
        assertEquals(changed.copy(appearance = changed.appearance.copy(theme = AppTheme.SLATE)), savedSettings())
    }

    @Test
    fun progressSurvivesARestart() {
        val progress = PlayerProgress(generation = 1, mapOf("a" to Attempt.Solved(9), "b" to Attempt.Failed))
        run { files ->
            val storage = DataStoreProgressStorage(files.open("progress"))
            assertEquals(PlayerProgress(), storage.load())
            storage.save(progress)
        }
        assertEquals(progress, run { files -> DataStoreProgressStorage(files.open("progress")).load() })
    }

    @Test
    fun damagedFileCountsAsEmpty() {
        fileSystem.createDirectories(directory)
        fileSystem.write(directory / "progress.preferences_pb") { write(byteArrayOf(0x00, 0x2A, 0x7F, -1, 0x13)) }
        val progress = PlayerProgress(attempts = mapOf("a" to Attempt.Solved(9)))
        run { files ->
            val storage = DataStoreProgressStorage(files.open("progress"))
            assertEquals(PlayerProgress(), storage.load())
            storage.save(progress)
            assertEquals(progress, storage.load())
        }
    }
}
