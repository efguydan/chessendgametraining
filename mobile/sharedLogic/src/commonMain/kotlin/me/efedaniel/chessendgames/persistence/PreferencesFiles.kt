package me.efedaniel.chessendgames.persistence

import androidx.datastore.core.DataStore
import androidx.datastore.core.handlers.ReplaceFileCorruptionHandler
import androidx.datastore.core.okio.OkioStorage
import androidx.datastore.preferences.core.PreferenceDataStoreFactory
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.PreferencesSerializer
import androidx.datastore.preferences.core.emptyPreferences
import kotlinx.coroutines.CoroutineScope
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
