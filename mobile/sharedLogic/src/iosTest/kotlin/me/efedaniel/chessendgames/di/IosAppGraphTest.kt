package me.efedaniel.chessendgames.di

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emptyFlow
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.NoCloudStore
import me.efedaniel.chessendgames.data.repository.SyncedProgressRepository
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.Challenge
import me.efedaniel.chessendgames.domain.model.PositionId
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.testutil.FakePlatformEngine
import me.efedaniel.chessendgames.testutil.lessonsFile
import me.efedaniel.chessendgames.testutil.positionsFile
import okio.FileSystem
import okio.Path
import platform.Foundation.NSDate
import platform.Foundation.NSRunLoop
import platform.Foundation.NSUUID
import platform.Foundation.dateWithTimeIntervalSinceNow
import platform.Foundation.runUntilDate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

class IosAppGraphTest {
    private val engine = FakePlatformEngine()

    private fun graph(directory: Path): AppGraph = createIosAppGraph(
        engine, positionsFile("endgamedatabase.json"), positionsFile("checkmate.json"), lessonsFile(), "TestApp/1.0",
        "$directory",
    )

    private fun emptyDirectory(): Path = FileSystem.SYSTEM_TEMPORARY_DIRECTORY / NSUUID().UUIDString

    @Test
    fun playsAPositionAgainstTheAppsEngine() {
        val graph = graph(emptyDirectory())
        // Without the network, so the engine is what answers.
        graph.settingsRepository.setPractice(PracticeSettings(useTablebase = false))

        val position = graph.positionCatalog[PositionId(category = 0, subcategory = 0, index = 0)]
        val store = graph.practiceStoreFactory.create(Challenge(position), player = null, recordsResult = true)
        store.onAction(PracticeUiAction.Play(assertNotNull(store.state.value.legalMoves.firstOrNull())))
        waitUntil { engine.searches.isNotEmpty() }

        val reply = store.state.value.board.legalMoves().first()
        engine.searches.single().completion.foundMate(reply.uci, -8)
        waitUntil { store.state.value.activity == PracticeActivity.IDLE }
        assertEquals(reply, store.state.value.lastMove)
        store.dispose()
    }

    @Test
    fun ownStorageDirectoryStartsCleanAndStaysOffICloud() {
        val directory = emptyDirectory()
        val graph = graph(directory)
        assertSame(NoCloudStore, (graph as IosAppGraph).cloudStore)
        assertTrue(graph.settingsRepository.settings.value.syncsProgress)
        val progress = graph.progressRepository as SyncedProgressRepository
        assertEquals(emptyMap(), progress.progress.value.attempts)

        progress.record(Attempt.Solved(9), "a")
        waitUntil { FileSystem.SYSTEM.exists(directory / "progress.preferences_pb") }
        assertEquals(emptyMap(), graph(emptyDirectory()).progressRepository.progress.value.attempts)
    }

    @Test
    fun startsSyncingBeforeAnyScreenAsksForProgress() {
        val reads = MutableStateFlow(0)
        val cloud = object : CloudStore {
            override val externalChanges = emptyFlow<Unit>()
            override fun read(): String? = null.also { reads.value += 1 }
            override fun write(value: String) = Unit
        }
        val directory = emptyDirectory()
        val graph =
            createGraph(engine, """{"categories":[]}""", "[]", lessonsFile(), "TestApp/1.0", { directory }, cloud)
        waitUntil { reads.value > 0 }
        assertSame(cloud, graph.cloudStore)
    }

    /** The main dispatcher only runs while the main run loop does. */
    private fun waitUntil(condition: () -> Boolean) {
        repeat(500) {
            if (condition()) return
            NSRunLoop.mainRunLoop.runUntilDate(NSDate.dateWithTimeIntervalSinceNow(0.01))
        }
        assertTrue(condition(), "timed out")
    }
}
