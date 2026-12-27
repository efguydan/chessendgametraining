package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.dropWhile
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.getAndUpdate
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlin.time.Duration.Companion.seconds

/** Keeps one value on this device. */
internal interface LocalStorage<T> {
    /** Throws when the device cannot read the value right now. */
    suspend fun load(): T

    suspend fun save(value: T)
}

/**
 * A value that is at hand in memory. Changes show in [value] at once and are saved in [scope], always the latest.
 *
 * If the saved value cannot be read at launch, the app starts with [initial] and keeps trying. Until that works
 * nothing is saved, so that a passing problem cannot replace what the player has. What they change in the meantime
 * is then applied to the saved value.
 */
internal class SavedState<T>(initial: T, private val storage: LocalStorage<T>, scope: CoroutineScope) {

    private val _value = MutableStateFlow(initial)
    val value: StateFlow<T> = _value.asStateFlow()

    /** The changes since launch, for as long as the saved value is unread. After that it is `null`. */
    private val changesBeforeReading = MutableStateFlow<List<(T) -> T>?>(emptyList())

    init {
        // Blocks, so that the first screen already shows the saved value.
        var reading = runBlocking { read() }
        scope.launch {
            while (reading.isFailure) {
                delay(1.seconds)
                reading = read()
            }
            val saved = reading.getOrThrow()
            _value.dropWhile { it == saved }.collect(::save)
        }
    }

    /**
     * Returns the value from before the change. [change] can run more than once, so it must have no effect of its own
     * and doing it twice must be harmless.
     */
    fun update(change: (T) -> T): T {
        changesBeforeReading.update { it?.plus(change) }
        return _value.getAndUpdate(change)
    }

    suspend fun awaitReading() {
        changesBeforeReading.first { it == null }
    }

    private suspend fun read(): Result<T> {
        val saved = try {
            storage.load()
        } catch (error: CancellationException) {
            throw error
        } catch (error: Exception) {
            return Result.failure(error)
        }
        do {
            val changes = changesBeforeReading.value.orEmpty()
            _value.value = changes.fold(saved) { value, change -> change(value) }
        } while (!changesBeforeReading.compareAndSet(changes, null))
        return Result.success(saved)
    }

    private suspend fun save(value: T) {
        try {
            storage.save(value)
        } catch (error: CancellationException) {
            throw error
        } catch (_: Exception) {
            // The device may be full. The app carries on with the value in memory, and the next change saves again.
        }
    }
}
