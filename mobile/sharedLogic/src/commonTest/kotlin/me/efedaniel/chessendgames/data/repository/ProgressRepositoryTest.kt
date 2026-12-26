package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PlayerProgress
import me.efedaniel.chessendgames.testutil.FakeCloud
import me.efedaniel.chessendgames.testutil.FakeProgressStorage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull

class ProgressRepositoryTest {
    private val cloud = FakeCloud()

    private fun progress(vararg attempts: Pair<String, Attempt>) = PlayerProgress(attempts = mapOf(*attempts))

    /** One of the player's devices. */
    private inner class Device(scope: TestScope, saved: PlayerProgress = PlayerProgress(), syncs: Boolean = true) {
        val storage = FakeProgressStorage(saved)
        val isSyncEnabled = MutableStateFlow(syncs)
        val repository = SyncedProgressRepository(storage, cloud.device(), isSyncEnabled, scope.backgroundScope)
        val progress get() = repository.progress.value
    }

    private val sharedProgress get() = cloud.value?.let(ProgressCodec::decode)

    @Test
    fun recordSaysWhatIsANewBest() = runTest {
        val phone = Device(this)
        val results = listOf(
            Attempt.Failed, Attempt.Solved(21), Attempt.Solved(25), Attempt.Failed, Attempt.Solved(17),
        ).map { phone.repository.record(it, "a") }
        assertEquals(listOf(false, true, false, false, true), results)
        assertEquals(Attempt.Solved(17), phone.progress["a"])
    }

    @Test
    fun startsFromWhatWasSavedAndSavesChanges() = runTest {
        val phone = Device(this, saved = progress("a" to Attempt.Solved(9)))
        assertEquals(Attempt.Solved(9), phone.progress["a"])
        // Before anything had the chance to run, so this also checks that the first change is not missed.
        phone.repository.record(Attempt.Solved(5), "b")
        runCurrent()
        assertEquals(progress("a" to Attempt.Solved(9), "b" to Attempt.Solved(5)), phone.storage.saved)
    }

    @Test
    fun devicesEndUpWithTheSameProgress() = runTest {
        val phone = Device(this, saved = progress("a" to Attempt.Solved(9), "b" to Attempt.Failed))
        val tablet = Device(this, saved = progress("a" to Attempt.Solved(7), "c" to Attempt.Solved(3)))
        runCurrent()
        val everything = progress("a" to Attempt.Solved(7), "b" to Attempt.Failed, "c" to Attempt.Solved(3))
        for (device in listOf(phone, tablet)) {
            assertEquals(everything, device.progress)
            assertEquals(everything, device.storage.saved)
        }
        assertEquals(everything, sharedProgress)
    }

    @Test
    fun devicesStopWritingOnceTheyAgree() = runTest {
        val phone = Device(this)
        val tablet = Device(this)
        runCurrent()
        assertEquals(0, cloud.writes, "there is nothing to share yet")

        phone.repository.record(Attempt.Solved(9), "a")
        runCurrent()
        assertEquals(Attempt.Solved(9), tablet.progress["a"])
        assertEquals(1, cloud.writes, "the tablet learned something but had nothing to add")

        // Both change before hearing from each other.
        phone.repository.record(Attempt.Solved(7), "b")
        tablet.repository.record(Attempt.Solved(5), "c")
        runCurrent()
        assertEquals(phone.progress, tablet.progress)
        assertEquals(3, cloud.writes)
    }

    @Test
    fun resetReachesOtherDevicesAndStays() = runTest {
        val solved = progress("a" to Attempt.Solved(9))
        val phone = Device(this, saved = solved)
        val tablet = Device(this, saved = solved)
        val drawer = Device(this, saved = solved, syncs = false)
        runCurrent()

        phone.repository.reset()
        assertNull(phone.progress["a"])
        runCurrent()
        assertNull(tablet.progress["a"])
        assertNull(tablet.storage.saved["a"])

        // A device that missed the reset must not bring the old results back.
        drawer.isSyncEnabled.value = true
        runCurrent()
        for (device in listOf(phone, tablet, drawer)) assertNull(device.progress["a"])

        phone.repository.record(Attempt.Solved(11), "a")
        runCurrent()
        for (device in listOf(phone, tablet, drawer)) assertEquals(Attempt.Solved(11), device.progress["a"])
    }

    @Test
    fun syncCanBeSwitchedWhileRunning() = runTest {
        val phone = Device(this, syncs = false)
        val tablet = Device(this)
        phone.repository.record(Attempt.Solved(9), "a")
        tablet.repository.record(Attempt.Solved(7), "b")
        runCurrent()
        assertNull(tablet.progress["a"])
        assertNull(phone.progress["b"])

        phone.isSyncEnabled.value = true
        runCurrent()
        assertEquals(progress("a" to Attempt.Solved(9), "b" to Attempt.Solved(7)), phone.progress)
        assertEquals(phone.progress, tablet.progress)

        phone.isSyncEnabled.value = false
        runCurrent()
        phone.repository.record(Attempt.Solved(5), "c")
        tablet.repository.record(Attempt.Solved(3), "d")
        runCurrent()
        assertNull(tablet.progress["c"])
        assertNull(phone.progress["d"])
        assertEquals(Attempt.Solved(5), phone.storage.saved["c"], "progress is still saved on the device")
    }

    @Test
    fun leavesCloudDataFromANewerVersionAlone() = runTest {
        val newer = listOf(
            """{"generation":0,"results":{"a":7},"streak":3}""",
            """{"generation":0,"results":{"a":{"halfMoves":7}}}""",
            "something else entirely",
        )
        for (value in newer) {
            cloud.value = value
            val phone = Device(this, saved = progress("b" to Attempt.Solved(9)))
            runCurrent()
            phone.repository.record(Attempt.Solved(5), "c")
            phone.repository.reset()
            phone.repository.record(Attempt.Solved(5), "c")
            runCurrent()
            assertEquals(value, cloud.value)
            assertEquals(Attempt.Solved(5), phone.storage.saved["c"], "progress is still saved on the device")
        }
        assertEquals(0, cloud.writes)
    }

    @Test
    fun syncsAgainOnceTheCloudIsReadable() = runTest {
        cloud.value = "something else entirely"
        val phone = Device(this, saved = progress("a" to Attempt.Solved(9)))
        runCurrent()
        cloud.device().write(ProgressCodec.encode(progress("b" to Attempt.Solved(7))))
        runCurrent()
        assertEquals(progress("a" to Attempt.Solved(9), "b" to Attempt.Solved(7)), phone.progress)
        assertEquals(phone.progress, sharedProgress)
    }

    @Test
    fun failedAttemptsAreSharedButAreNoRecord() = runTest {
        val phone = Device(this)
        val tablet = Device(this)
        assertFalse(phone.repository.record(Attempt.Failed, "a"))
        runCurrent()
        assertEquals(Attempt.Failed, tablet.progress["a"])
    }
}
