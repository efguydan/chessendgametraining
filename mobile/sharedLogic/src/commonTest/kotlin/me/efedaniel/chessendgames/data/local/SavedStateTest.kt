package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.testutil.FakeStorage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration.Companion.seconds

class SavedStateTest {
    private val storage = FakeStorage(listOf("saved"))

    private fun TestScope.state() = SavedState(emptyList(), storage, backgroundScope)

    @Test
    fun startsWithWhatIsSavedAndSavesChanges() = runTest {
        val state = state()
        assertEquals(listOf("saved"), state.value.value)
        // Before anything had the chance to run, so this also checks that the first change is not missed.
        assertEquals(listOf("saved"), state.update { it + "new" })
        assertEquals(listOf("saved", "new"), state.value.value)
        runCurrent()
        assertEquals(listOf("saved", "new"), storage.saved)
    }

    @Test
    fun savesNothingUntilTheSavedValueIsRead() = runTest {
        storage.isReadable = false
        val state = state()
        var isRead = false
        backgroundScope.launch {
            state.awaitReading()
            isRead = true
        }
        state.update { it + "new" }
        assertEquals(listOf("new"), state.value.value)
        advanceTimeBy(5.seconds)
        assertEquals(listOf("saved"), storage.saved)
        assertFalse(isRead)

        storage.isReadable = true
        advanceTimeBy(2.seconds)
        assertEquals(listOf("saved", "new"), state.value.value)
        assertEquals(listOf("saved", "new"), storage.saved)
        assertTrue(isRead)

        state.update { it + "newer" }
        runCurrent()
        assertEquals(listOf("saved", "new", "newer"), storage.saved)
    }

    @Test
    fun keepsWorkingWhenAWriteFails() = runTest {
        val state = state()
        storage.isWritable = false
        state.update { it + "lost" }
        runCurrent()
        assertEquals(listOf("saved"), storage.saved)
        storage.isWritable = true
        state.update { it + "new" }
        runCurrent()
        assertEquals(listOf("saved", "lost", "new"), storage.saved)
    }
}
