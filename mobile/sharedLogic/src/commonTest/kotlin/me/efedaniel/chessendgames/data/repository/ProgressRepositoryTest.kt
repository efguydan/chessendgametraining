package me.efedaniel.chessendgames.data.repository

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.PlayerProgress
import me.efedaniel.chessendgames.testutil.FakeCloud
import me.efedaniel.chessendgames.testutil.FakeStorage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.time.Duration.Companion.seconds

class ProgressRepositoryTest {
    private val cloud = FakeCloud()

    private val noResults = emptyMap<String, Attempt>()

    private fun solved(vararg results: Pair<String, Int>) = results.toMap().mapValues { Attempt.Solved(it.value) }

    /** One of the player's devices. Without [saved] it is new, and starts progress of its own. */
    private inner class Device(
        scope: TestScope,
        saved: Map<String, Attempt> = emptyMap(),
        syncs: Boolean = true,
        isReadable: Boolean = true,
    ) {
        val storage = FakeStorage(PlayerProgress.startNew().let { PlayerProgress(0, saved, it.lineage) }, isReadable)
        val isSyncEnabled = MutableStateFlow(syncs)
        private val repository =
            SyncedProgressRepository(storage, cloud.device(), isSyncEnabled, scope.backgroundScope)

        val results get() = repository.progress.value.attempts
        val savedResults get() = storage.saved.attempts

        fun record(attempt: Attempt, fen: String) = repository.record(attempt, fen)
        fun solve(fen: String, halfMoves: Int) = repository.record(Attempt.Solved(halfMoves), fen)
        fun reset() = repository.reset()
    }

    private val sharedResults get() = ProgressCodec.decode(cloud.value!!)!!.attempts

    @Test
    fun recordSaysWhatIsANewBest() = runTest {
        val phone = Device(this)
        val results = listOf(
            Attempt.Failed, Attempt.Solved(21), Attempt.Solved(25), Attempt.Failed, Attempt.Solved(17),
        ).map { phone.record(it, "a") }
        // The first win beats nothing.
        assertEquals(listOf(false, false, false, false, true), results)
        assertEquals(solved("a" to 17), phone.results)
    }

    @Test
    fun startsFromWhatWasSavedAndSavesChanges() = runTest {
        val phone = Device(this, saved = solved("a" to 9))
        phone.solve("b", 5)
        runCurrent()
        assertEquals(solved("a" to 9, "b" to 5), phone.results)
        assertEquals(phone.results, phone.savedResults)
    }

    @Test
    fun devicesEndUpWithTheSameProgress() = runTest {
        val phone = Device(this, saved = solved("a" to 9) + ("b" to Attempt.Failed))
        val tablet = Device(this, saved = solved("a" to 7, "c" to 3))
        runCurrent()
        val everything = solved("a" to 7, "c" to 3) + ("b" to Attempt.Failed)
        for (device in listOf(phone, tablet)) {
            assertEquals(everything, device.results)
            assertEquals(everything, device.savedResults)
        }
        assertEquals(everything, sharedResults)
        assertEquals(phone.storage.saved, tablet.storage.saved)
    }

    @Test
    fun devicesStopWritingOnceTheyAgree() = runTest {
        val phone = Device(this)
        val tablet = Device(this)
        runCurrent()
        assertEquals(0, cloud.writes, "there is nothing to share yet")

        phone.solve("a", 9)
        runCurrent()
        assertEquals(solved("a" to 9), tablet.results)
        assertEquals(1, cloud.writes, "the tablet learned something but had nothing to add")

        // Both change before hearing from each other.
        phone.solve("b", 7)
        tablet.solve("c", 5)
        runCurrent()
        assertEquals(phone.results, tablet.results)
        assertEquals(3, cloud.writes)
    }

    @Test
    fun resetReachesOtherDevicesAndStays() = runTest {
        // The phone only ever wrote, and never heard back. It still has to accept the reset.
        val phone = Device(this, saved = solved("a" to 9))
        runCurrent()
        val tablet = Device(this)
        val drawer = Device(this)
        runCurrent()
        drawer.isSyncEnabled.value = false
        runCurrent()

        tablet.reset()
        assertEquals(noResults, tablet.results)
        runCurrent()
        assertEquals(noResults, phone.results)
        assertEquals(noResults, phone.savedResults)

        // This device missed the reset. It must not bring the old results back, and loses what it solved meanwhile.
        drawer.solve("b", 5)
        drawer.isSyncEnabled.value = true
        runCurrent()
        for (device in listOf(phone, tablet, drawer)) assertEquals(noResults, device.results)

        phone.solve("a", 11)
        runCurrent()
        for (device in listOf(phone, tablet, drawer)) assertEquals(solved("a" to 11), device.results)
    }

    @Test
    fun newDeviceKeepsWhatWasSolvedBeforeTheFirstDownload() = runTest {
        val phone = Device(this)
        phone.solve("a", 9)
        runCurrent()
        // Only now does iCloud deliver what the player's other devices shared, and it replaces what the phone wrote.
        val home = PlayerProgress(generation = 3, solved("b" to 7), lineage = "home")
        cloud.device().write(ProgressCodec.encode(home))
        runCurrent()
        val everything = PlayerProgress(generation = 3, solved("a" to 9, "b" to 7), lineage = "home")
        assertEquals(everything, phone.storage.saved)
        assertEquals(everything, ProgressCodec.decode(cloud.value!!))
    }

    @Test
    fun resetsBeforeTheFirstSyncDoNotClearTheCloud() = runTest {
        val phone = Device(this)
        runCurrent()
        repeat(5) { phone.reset() }
        runCurrent()
        cloud.device().write(ProgressCodec.encode(PlayerProgress(0, solved("a" to 9), lineage = "home")))
        runCurrent()
        assertEquals(solved("a" to 9), phone.results)
        assertEquals(solved("a" to 9), sharedResults)
    }

    @Test
    fun resetWithSyncOffOnlyClearsThisDevice() = runTest {
        val phone = Device(this, saved = solved("a" to 9))
        val tablet = Device(this)
        runCurrent()
        phone.isSyncEnabled.value = false
        runCurrent()

        phone.reset()
        phone.solve("b", 7)
        runCurrent()
        assertEquals(solved("b" to 7), phone.results)
        assertEquals(phone.results, phone.savedResults)
        assertEquals(solved("a" to 9), tablet.results)

        phone.isSyncEnabled.value = true
        runCurrent()
        for (device in listOf(phone, tablet)) assertEquals(solved("a" to 9, "b" to 7), device.results)
    }

    @Test
    fun unreadableProgressIsNeitherLostNorShared() = runTest {
        val tablet = Device(this, saved = solved("b" to 5))
        val phone = Device(this, saved = solved("a" to 9), isReadable = false)
        phone.solve("c", 3)
        advanceTimeBy(5.seconds)
        assertEquals(solved("a" to 9), phone.savedResults)
        assertEquals(solved("b" to 5), sharedResults)

        phone.storage.isReadable = true
        advanceTimeBy(2.seconds)
        val everything = solved("a" to 9, "b" to 5, "c" to 3)
        assertEquals(everything, phone.results)
        assertEquals(everything, phone.savedResults)
        assertEquals(everything, tablet.results)
    }

    @Test
    fun resetWinsOverProgressThatWasUnreadable() = runTest {
        val phone = Device(this, saved = solved("a" to 9), isReadable = false)
        phone.reset()
        phone.solve("b", 7)
        phone.storage.isReadable = true
        advanceTimeBy(2.seconds)
        assertEquals(solved("b" to 7), phone.results)
        assertEquals(solved("b" to 7), phone.savedResults)
    }

    @Test
    fun syncCanBeSwitchedWhileRunning() = runTest {
        val phone = Device(this, syncs = false)
        val tablet = Device(this)
        phone.solve("a", 9)
        tablet.solve("b", 7)
        runCurrent()
        assertEquals(solved("b" to 7), tablet.results)
        assertEquals(solved("a" to 9), phone.results)

        phone.isSyncEnabled.value = true
        runCurrent()
        assertEquals(solved("a" to 9, "b" to 7), phone.results)
        assertEquals(phone.results, tablet.results)

        phone.isSyncEnabled.value = false
        runCurrent()
        phone.solve("c", 5)
        tablet.solve("d", 3)
        runCurrent()
        assertEquals(solved("a" to 9, "b" to 7, "c" to 5), phone.results)
        assertEquals(solved("a" to 9, "b" to 7, "d" to 3), tablet.results)
        assertEquals(phone.results, phone.savedResults, "progress is still saved on the device")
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
            val phone = Device(this, saved = solved("b" to 9))
            runCurrent()
            phone.solve("c", 5)
            phone.reset()
            phone.solve("c", 5)
            runCurrent()
            assertEquals(value, cloud.value)
            assertEquals(solved("c" to 5), phone.savedResults, "progress is still saved on the device")
        }
        assertEquals(0, cloud.writes)
    }

    @Test
    fun syncsAgainOnceTheCloudIsReadable() = runTest {
        cloud.value = "something else entirely"
        val phone = Device(this, saved = solved("a" to 9))
        runCurrent()
        cloud.device().write(ProgressCodec.encode(PlayerProgress(0, solved("b" to 7), lineage = "home")))
        runCurrent()
        assertEquals(solved("a" to 9, "b" to 7), phone.results)
        assertEquals(phone.results, sharedResults)
    }

    @Test
    fun failedAttemptsAreSharedButAreNoRecord() = runTest {
        val phone = Device(this)
        val tablet = Device(this)
        assertFalse(phone.record(Attempt.Failed, "a"))
        runCurrent()
        assertEquals(mapOf<String, Attempt>("a" to Attempt.Failed), tablet.results)
    }
}
