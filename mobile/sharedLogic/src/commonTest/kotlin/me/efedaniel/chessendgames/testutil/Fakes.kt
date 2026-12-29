package me.efedaniel.chessendgames.testutil

import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.LocalStorage
import me.efedaniel.chessendgames.data.local.PlatformEngine
import me.efedaniel.chessendgames.data.local.SearchCompletion
import me.efedaniel.chessendgames.data.local.SearchHandle
import me.efedaniel.chessendgames.data.repository.SettingsRepository
import me.efedaniel.chessendgames.data.repository.Tablebase
import me.efedaniel.chessendgames.data.repository.TablebaseResult
import me.efedaniel.chessendgames.domain.model.AppSettings
import me.efedaniel.chessendgames.domain.model.AppearanceSettings
import me.efedaniel.chessendgames.domain.model.PracticeSettings

/** Keeps the searches it is asked for, and leaves answering them to the test. */
internal class FakePlatformEngine : PlatformEngine {
    class Search(
        val fen: String,
        val moves: List<String>,
        val depth: Int,
        val enough: Int,
        val milliseconds: Int,
        val completion: SearchCompletion,
    ) : SearchHandle {
        var cancellations = 0
            private set

        override fun cancel() {
            cancellations += 1
        }
    }

    val searches = mutableListOf<Search>()

    override fun search(
        fen: String,
        moves: List<String>,
        depth: Int,
        enough: Int,
        milliseconds: Int,
        completion: SearchCompletion,
    ): SearchHandle = Search(fen, moves, depth, enough, milliseconds, completion).also { searches += it }
}

/** Answers with [result], or fails as if offline. */
internal class FakeTablebase(var result: TablebaseResult? = null) : Tablebase {
    /** Wants to be left alone, as after too many requests. */
    var isSilent = false

    override suspend fun lookup(fen: String): TablebaseResult? = if (isSilent) null else result ?: error("offline")
}

internal class FakeSettingsRepository(practice: PracticeSettings = PracticeSettings()) : SettingsRepository {
    override val settings = MutableStateFlow(AppSettings(practice))

    override fun setPractice(practice: PracticeSettings) = settings.update { it.copy(practice = practice) }
    override fun setAppearance(appearance: AppearanceSettings) = settings.update { it.copy(appearance = appearance) }
    override fun setSyncsProgress(syncsProgress: Boolean) = settings.update { it.copy(syncsProgress = syncsProgress) }
}

internal class FakeStorage<T>(var saved: T, var isReadable: Boolean = true) : LocalStorage<T> {
    var isWritable = true

    override suspend fun load(): T = if (isReadable) saved else error("cannot read right now")

    override suspend fun save(value: T) {
        if (isWritable) saved = value else error("the device is full")
    }
}

/** The value a player's devices share. A write reaches every device but the one that made it. */
internal class FakeCloud(var value: String? = null) {
    var writes = 0
        private set

    private val devices = mutableListOf<Device>()

    fun device(): CloudStore = Device().also { devices += it }

    private inner class Device : CloudStore {
        override val externalChanges = MutableSharedFlow<Unit>(extraBufferCapacity = 100)

        override fun read(): String? = value

        override fun write(value: String) {
            writes += 1
            this@FakeCloud.value = value
            devices.filter { it !== this }.forEach { it.externalChanges.tryEmit(Unit) }
        }
    }
}
