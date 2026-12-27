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
import me.efedaniel.chessendgames.data.repository.SavedSettingsRepository
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppTheme
import me.efedaniel.chessendgames.domain.model.AppearanceMode
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PieceStyle
import me.efedaniel.chessendgames.domain.model.PlayerProgress
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import okio.ForwardingFileSystem
import okio.IOException
import okio.Path
import okio.Path.Companion.toPath
import okio.Source
import okio.fakefilesystem.FakeFileSystem
import kotlin.concurrent.Volatile
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFails
import kotlin.test.assertNotEquals
import kotlin.test.assertNull

/** Runs on real threads, as DataStore does in the app. */
class PreferencesTest {
    @Volatile
    private var isReadable = true
    private val fileSystem = object : ForwardingFileSystem(FakeFileSystem()) {
        override fun source(file: Path): Source =
            if (isReadable) super.source(file) else throw IOException("cannot read right now")
    }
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

    private val progressKey = stringPreferencesKey("progress")
    private val themeKey = stringPreferencesKey("theme")

    private val progress = PlayerProgress(1, mapOf("a" to Attempt.Solved(9), "b" to Attempt.Failed), lineage = "home")

    /** Every setting differs from its default. */
    private val changed = AppSettings(
        practice = PracticeSettings(
            useTablebase = false,
            countsRepetition = false,
            searchDepth = 12,
            searchSeconds = 3,
            trivialPositions = TrivialPositions.PLAY_ON,
            showsMovesToMate = true,
            allowsPremoves = false,
        ),
        appearance = AppearanceSettings(AppTheme.PLUM, AppearanceMode.DARK, PieceStyle.CLASSIC),
        syncsProgress = false,
    )

    private fun loadSettings() = run { files -> DataStoreSettingsStorage(files.open("settings")).load() }

    private fun saveSettings(settings: AppSettings) =
        run { files -> DataStoreSettingsStorage(files.open("settings")).save(settings) }

    @Test
    fun settingsSurviveARestart() {
        run { files ->
            val store = files.open("settings")
            val repository = SavedSettingsRepository(DataStoreSettingsStorage(store), this)
            assertEquals(AppSettings(), repository.settings.value)
            repository.setPractice(changed.practice)
            repository.setAppearance(changed.appearance)
            repository.setSyncsProgress(changed.syncsProgress)
            assertEquals(changed, repository.settings.value)
            // Saving happens in the background, so wait until the last of the changes is there.
            store.data.first { it[booleanPreferencesKey("syncsProgress")] == false }
        }
        assertEquals(changed, loadSettings())
    }

    @Test
    fun unknownChoiceFallsBackToItsDefaultAlone() {
        saveSettings(changed)
        run { files -> files.open("settings").edit { it[themeKey] = "FROM_A_NEWER_VERSION" } }
        val expected = changed.copy(appearance = changed.appearance.copy(theme = AppTheme.SLATE))
        assertEquals(expected, loadSettings())

        // Changing something else leaves the unknown choice for the version that knows it.
        saveSettings(expected.copy(syncsProgress = true))
        assertEquals("FROM_A_NEWER_VERSION", run { files -> files.open("settings").data.first()[themeKey] })
        saveSettings(changed.copy(appearance = AppearanceSettings(theme = AppTheme.GREEN)))
        assertEquals(AppTheme.GREEN, loadSettings().appearance.theme)
    }

    @Test
    fun progressSurvivesARestart() {
        run { files -> DataStoreProgressStorage(files.open("progress")).save(progress) }
        assertEquals(progress, run { files -> DataStoreProgressStorage(files.open("progress")).load() })
    }

    @Test
    fun everyNewDeviceStartsItsOwnProgress() {
        val storages = listOf("one", "other")
        val (one, other) = run { files -> storages.map { DataStoreProgressStorage(files.open(it)).load() } }
        assertEquals(emptyMap(), one.attempts)
        assertNotEquals(one.lineage, other.lineage)
    }

    @Test
    fun failedReadIsNotMistakenForAnEmptyFile() {
        run { files -> DataStoreProgressStorage(files.open("progress")).save(progress) }
        saveSettings(changed)
        run { files ->
            val progressStorage = DataStoreProgressStorage(files.open("progress"))
            val settingsStorage = DataStoreSettingsStorage(files.open("settings"))
            isReadable = false
            assertFails { progressStorage.load() }
            assertFails { settingsStorage.load() }
            isReadable = true
            assertEquals(progress, progressStorage.load())
            assertEquals(changed, settingsStorage.load())
        }
    }

    @Test
    fun keepsACopyOfProgressItCannotRead() {
        val newer = """{"generation":0,"results":{"a":7},"streak":3}"""
        run { files -> files.open("progress").edit { it[progressKey] = newer } }
        val copy = stringPreferencesKey("unreadableProgress")
        run { files ->
            val store = files.open("progress")
            val storage = DataStoreProgressStorage(store)
            assertEquals(emptyMap(), storage.load().attempts)
            assertNull(store.data.first()[copy])
            storage.save(progress)
            storage.save(progress.recording(Attempt.Solved(3), "c"))
            assertEquals(newer, store.data.first()[copy])
            assertEquals(setOf("a", "b", "c"), storage.load().attempts.keys)
        }
    }

    @Test
    fun damagedFileCountsAsEmpty() {
        fileSystem.createDirectories(directory)
        fileSystem.write(directory / "progress.preferences_pb") { write(byteArrayOf(0x00, 0x2A, 0x7F, -1, 0x13)) }
        run { files ->
            val storage = DataStoreProgressStorage(files.open("progress"))
            assertEquals(emptyMap(), storage.load().attempts)
            storage.save(progress)
            assertEquals(progress, storage.load())
        }
    }
}
