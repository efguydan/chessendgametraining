package me.efedaniel.chessendgames.persistence

import androidx.datastore.core.DataStore
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.core.okio.OkioStorage
import androidx.datastore.preferences.core.MutablePreferences
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.PreferencesSerializer
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.emptyPreferences
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.catch
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import okio.FileSystem
import okio.Path

/** Where the app keeps its preferences files. */
internal class PreferencesFiles(
    private val fileSystem: FileSystem,
    private val scope: CoroutineScope,
    private val directory: () -> Path,
) {
    /** Open each [name] once per process: DataStore refuses a second instance on the same file. */
    fun open(name: String): DataStore<Preferences> = PreferenceDataStoreFactory.create(
        storage = OkioStorage(fileSystem, PreferencesSerializer) { directory() / "$name.preferences_pb" },
        // A damaged file costs the player its contents, but the app still starts.
        corruptionHandler = ReplaceFileCorruptionHandler { emptyPreferences() },
        scope = scope,
    )
}

/** Reads the file before returning, so what depends on it starts with the real values. */
internal fun DataStore<Preferences>.readBlocking(): Preferences =
    runBlocking { data.catch { emit(emptyPreferences()) }.first() }

/** Saves a change, or gives up quietly when the device refuses the write, for example because it is full. */
internal suspend fun DataStore<Preferences>.save(change: (MutablePreferences) -> Unit) {
    try {
        edit { change(it) }
    } catch (error: CancellationException) {
        throw error
    } catch (_: Exception) {
        // The app carries on with the value in memory, and the next change saves again.
    }
}
