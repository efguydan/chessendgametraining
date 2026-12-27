package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.flow.merge
import kotlinx.coroutines.launch
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.LocalStorage
import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.data.local.SavedState
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PlayerProgress
import kotlin.concurrent.Volatile

/** The player's results, saved on this device and shared with their other devices. */
public interface ProgressRepository {
    public val progress: StateFlow<PlayerProgress>

    /**
     * Clears every result. While progress syncs, this clears the player's other devices too, including what they
     * solved offline and have not shared yet. With sync off it clears only this device, and turning sync on later
     * brings back what the other devices shared.
     */
    public fun reset()
}

internal fun interface ResultRecorder {
    /** Stores a result and returns whether it beats an earlier one. The first time a position is solved, it does not. */
    fun record(attempt: Attempt, fen: String): Boolean
}

/**
 * Changes show in [progress] at once. Saving and syncing follow in [scope], which must run one coroutine at a time.
 */
internal class SyncedProgressRepository(
    storage: LocalStorage<PlayerProgress>,
    private val cloud: CloudStore,
    isSyncEnabled: Flow<Boolean>,
    scope: CoroutineScope,
) : ProgressRepository, ResultRecorder {

    private val saved = SavedState(PlayerProgress(), storage, scope)
    override val progress: StateFlow<PlayerProgress> = saved.value

    @Volatile
    private var isSyncing = false

    init {
        scope.launch {
            // Before the saved progress has been read, this device does not know what it has to share.
            saved.awaitReading()
            isSyncEnabled.collectLatest { isEnabled ->
                isSyncing = isEnabled
                // The progress flow starts with its current value, so turning sync on merges straight away.
                if (isEnabled) merge(progress, cloud.externalChanges).collect { sync() }
            }
        }
    }

    override fun record(attempt: Attempt, fen: String): Boolean {
        val before = saved.update { it.recording(attempt, fen) }
        return before[fen] is Attempt.Solved && before.recording(attempt, fen) != before
    }

    override fun reset() {
        val reachesOtherDevices = isSyncing
        saved.update { it.cleared(reachesOtherDevices) }
    }

    /**
     * Brings this device and the cloud to the same progress. Writes only when the cloud is missing something:
     * a write wakes the other devices, so writing back what they already know would never end.
     *
     * A value this version cannot read may come from a newer one, so it is left alone.
     */
    private fun sync() {
        val stored = cloud.read()
        if (stored == null) {
            val ours = progress.value
            if (ours.attempts.isNotEmpty()) cloud.write(ProgressCodec.encode(ours))
            return
        }
        val theirs = ProgressCodec.decode(stored) ?: return
        saved.update { it.joining(theirs) }
        val ours = progress.value
        if (ours != theirs) cloud.write(ProgressCodec.encode(ours))
    }
}
