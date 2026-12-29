package me.efedaniel.chessendgames.di

import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.emptyFlow
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.NoCloudStore
import me.efedaniel.chessendgames.data.repository.SyncedProgressRepository
import me.efedaniel.chessendgames.domain.model.Approach
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.Challenge
import me.efedaniel.chessendgames.domain.model.LessonPositionId
import me.efedaniel.chessendgames.domain.model.NextInLesson
import me.efedaniel.chessendgames.domain.model.PositionId
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.testutil.FakePlatformEngine
import me.efedaniel.chessendgames.testutil.approachesFile
import me.efedaniel.chessendgames.testutil.composersFile
import me.efedaniel.chessendgames.testutil.correctionsFile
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
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

class IosAppGraphTest {
    private val engine = FakePlatformEngine()

    private fun graph(directory: Path): AppGraph = createIosAppGraph(
        engine, positionsFile("endgamedatabase.json"), positionsFile("checkmate.json"), composersFile(),
        correctionsFile(), lessonsFile(), approachesFile(), "TestApp/1.0", "$directory",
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
    fun aLessonPositionIsPlayedAndRecordedLikeAnyOther() {
        val graph = graph(emptyDirectory())
        graph.settingsRepository.setPractice(PracticeSettings(useTablebase = false))
        val lesson = assertNotNull(graph.lessonCatalog["rook-pawn-draw"])
        val first = LessonPositionId(lesson.id, index = 0)

        // The main line ends in stalemate, which is the draw the player needs.
        val challenge = Challenge(graph.lessonCatalog[first].endgame)
        val store = graph.practiceStoreFactory.create(challenge, player = null, recordsResult = true)
        for (step in lesson.line) {
            val move = step.played.move
            if (step.played.side == store.player) {
                store.onAction(PracticeUiAction.Play(move))
            } else {
                waitUntil { engine.searches.isNotEmpty() }
                engine.searches.removeAt(0).completion.found(move.uci)
                waitUntil { store.state.value.activity == PracticeActivity.IDLE }
            }
        }
        assertEquals(true, store.state.value.outcome?.goalAchieved)
        store.dispose()

        val progress = graph.progressRepository.progress.value
        assertEquals(1, progress.solvedCount(lesson))
        assertEquals(
            NextInLesson.Position(first.copy(index = 1)),
            graph.lessonCatalog.next(first, progress, wasFinished = false),
        )
    }

    @Test
    fun theApproachesFitTheCatalogueAndTheLessons() {
        val graph = graph(emptyDirectory())
        val id = PositionId(category = 0, subcategory = 1, index = 0).subcategoryId
        assertEquals("Rook", graph.positionCatalog[id].name)
        assertEquals("basic-rook", assertIs<Approach.ShortLesson>(graph.approachCatalog[id]).id)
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
        val noComposers = """{"version":1,"composers":{}}"""
        val noCorrections = """{"version":1,"corrections":{}}"""
        val noApproaches = """{"version":1,"shortLessons":[],"classicLessons":[]}"""
        val graph = createGraph(
            engine, """{"categories":[]}""", "[]", noComposers, noCorrections, lessonsFile(), noApproaches,
            "TestApp/1.0", { directory }, cloud,
        )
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
