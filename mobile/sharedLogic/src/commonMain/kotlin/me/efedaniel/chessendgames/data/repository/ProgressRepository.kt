package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.merge
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.flow.updateAndGet
import kotlinx.coroutines.launch
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.data.local.ProgressStorage
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PlayerProgress

/** The player's results, saved on this device and shared with their other devices. */
public interface ProgressRepository {
    public val progress: StateFlow<PlayerProgress>

    /** Clears every result, here and on the player's other devices. */
    public fun reset()
}

internal fun interface ResultRecorder {
    /** Stores a result and returns whether it is a new personal best. */
    fun record(attempt: Attempt, fen: String): Boolean
}

/**
 * Changes show in [progress] at once. Saving and syncing follow in [scope], which must run one coroutine at a time.
 */
internal class SyncedProgressRepository(
    storage: ProgressStorage,
    private val cloud: CloudStore,
    isSyncEnabled: Flow<Boolean>,
    scope: CoroutineScope,
) : ProgressRepository, ResultRecorder {

    private val _progress = MutableStateFlow(storage.load())
    override val progress: StateFlow<PlayerProgress> = _progress.asStateFlow()

    init {
        val saved = _progress.value
        scope.launch {
            _progress.dropWhile { it == saved }.collect(storage::save)
        }
        scope.launch {
            isSyncEnabled.collectLatest { isEnabled ->
                // The progress flow starts with its current value, so turning sync on merges straight away.
                if (isEnabled) merge(_progress, cloud.externalChanges).collect { sync() }
            }
        }
    }

    override fun record(attempt: Attempt, fen: String): Boolean {
        var isNewBest = false
        _progress.update { current ->
            current.recording(attempt, fen).also {
                isNewBest = attempt is Attempt.Solved && it[fen] != current[fen]
            }
        }
        return isNewBest
    }

    override fun reset() {
        _progress.update { it.reset() }
    }

    /**
     * Brings this device and the cloud to the same progress. Writes only when the cloud is missing something:
     * a write wakes the other devices, so writing back what they already know would never end.
     *
     * A value this version cannot read may come from a newer one, so it is left alone.
     */
    private fun sync() {
        val stored = cloud.read()
        val theirs = if (stored == null) PlayerProgress() else ProgressCodec.decode(stored) ?: return
        val merged = _progress.updateAndGet { it.merged(theirs) }
        if (merged != theirs) cloud.write(ProgressCodec.encode(merged))
    }
}
