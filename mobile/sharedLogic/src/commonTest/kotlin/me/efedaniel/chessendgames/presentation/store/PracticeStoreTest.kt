package me.efedaniel.chessendgames.presentation.store

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.local.PlatformChessEngine
import me.efedaniel.chessendgames.data.repository.ResultRecorder
import me.efedaniel.chessendgames.data.repository.TablebaseResult
import me.efedaniel.chessendgames.data.repository.TablebaseResult.Candidate
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.Challenge
import me.efedaniel.chessendgames.domain.model.FenException
import me.efedaniel.chessendgames.domain.model.GameEnd
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.Side
import me.efedaniel.chessendgames.domain.model.Square
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import me.efedaniel.chessendgames.domain.usecase.ChessEngine
import me.efedaniel.chessendgames.domain.usecase.EngineException
import me.efedaniel.chessendgames.domain.usecase.EngineReply
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.domain.usecase.MoveAdvisor
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeNotice
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.presentation.state.PracticeUiEvent
import me.efedaniel.chessendgames.testutil.FakePlatformEngine
import me.efedaniel.chessendgames.testutil.FakeSettingsRepository
import me.efedaniel.chessendgames.testutil.FakeTablebase
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/** 1. Kf7 Kh7 2. Qh1# */
private const val MATE_IN_TWO = "7k/8/5K2/8/8/8/8/6Q1 w - - 0 1"

/** 1. Qxg2 leaves Black with a bare king. */
private const val ALMOST_TRIVIAL = "7k/8/5K2/8/8/8/6p1/6Q1 w - - 0 1"

/** Answers with a prepared move for each number of half-moves already played. */
private class ScriptedEngine(
    val replies: MutableMap<Int, String>,
    private val score: EngineScore = EngineScore.Mate(-1),
) : ChessEngine {
    override suspend fun bestMove(fen: String, moves: List<Move>, limit: SearchLimit): EngineReply {
        val reply = replies[moves.size]?.let(Move::of) ?: throw EngineException("not in the script")
        return EngineReply(reply, score)
    }
}

private class Harness(
    private val testScope: TestScope,
    fen: String,
    engine: ChessEngine,
    goal: Goal = Goal.CHECKMATE,
    moveLimit: Int? = null,
    player: Side? = null,
    pace: Duration = Duration.ZERO,
    tablebase: FakeTablebase = FakeTablebase(),
    settings: PracticeSettings = PracticeSettings(useTablebase = false),
) {
    val settings = FakeSettingsRepository(settings)
    val results = mutableListOf<Attempt>()
    val events = mutableListOf<PracticeUiEvent>()
    val notices get() = events.filterIsInstance<PracticeUiEvent.Noticed>().map { it.notice }

    val store = PracticeStore(
        challenge = Challenge(fen, goal, mateIn = null, moveLimit = moveLimit),
        player = player,
        settings = this.settings,
        advisor = MoveAdvisor(engine, tablebase),
        recorder = ResultRecorder { attempt, _ -> results.add(attempt) && attempt != Attempt.Failed },
        scope = CoroutineScope(StandardTestDispatcher(testScope.testScheduler) + SupervisorJob()),
        pace = pace,
    )
    val state get() = store.state.value
    val sans get() = state.line.map { it.played.san }

    init {
        testScope.backgroundScope.launch { store.events.collect { events += it } }
        testScope.runCurrent()
    }

    fun play(vararg moves: String) = moves.forEach { act(PracticeUiAction.Play(Move.of(it)!!)) }

    /** Performs the action and waits for the app to finish what it started. */
    fun act(action: PracticeUiAction) {
        store.onAction(action)
        settle()
    }

    fun settle() {
        testScope.advanceUntilIdle()
        // Events are collected as background work, which is not waited for.
        testScope.runCurrent()
        assertEquals(PracticeActivity.IDLE, state.activity)
    }
}

class PracticeStoreTest {
    private fun TestScope.harness(
        fen: String,
        vararg replies: Pair<Int, String>,
        goal: Goal = Goal.CHECKMATE,
        moveLimit: Int? = null,
        player: Side? = null,
        score: EngineScore = EngineScore.Mate(-1),
        pace: Duration = Duration.ZERO,
        settings: PracticeSettings = PracticeSettings(useTablebase = false),
    ) = Harness(
        this, fen, ScriptedEngine(mutableMapOf(*replies), score), goal, moveLimit, player, pace, settings = settings,
    )

    @Test
    fun winningRecordsTheResult() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        harness.play("f6f7", "g1h1")
        val outcome = assertNotNull(harness.state.outcome)
        assertEquals(GameEnd.CHECKMATE, outcome.end)
        assertTrue(outcome.goalAchieved && outcome.isNewBest && !outcome.isAssisted)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 3)), harness.results)
        assertEquals(listOf<PracticeNotice>(PracticeNotice.MateAvailable(1)), harness.notices)
        assertEquals(PracticeUiEvent.Finished(outcome), harness.events.last())
    }

    @Test
    fun hintDoesNotMoveAndMarksTheAttemptAssisted() = runTest {
        val harness = harness(MATE_IN_TWO, 0 to "f6f7", 1 to "h8h7")
        harness.act(PracticeUiAction.RequestHint)
        assertEquals("f6f7", harness.state.hint?.uci)
        assertEquals("Kf7", harness.state.hintSan)
        assertTrue(harness.state.line.isEmpty())
        harness.play("f6f7", "g1h1")
        assertEquals(true, harness.state.outcome?.isAssisted)
        assertTrue(harness.results.isEmpty())
    }

    @Test
    fun solvingPlaysBothSides() = runTest {
        val harness = harness(MATE_IN_TWO, 0 to "f6f7", 1 to "h8h7", 2 to "g1h1")
        harness.act(PracticeUiAction.Solve)
        assertEquals(listOf("Kf7", "Kh7", "Qh1#"), harness.sans)
        assertTrue(harness.results.isEmpty())
    }

    @Test
    fun matePuzzleFailsOverTheMoveLimit() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7", moveLimit = 1)
        harness.play("f6f7", "g1h1")
        assertEquals(false, harness.state.outcome?.goalAchieved)
        assertEquals(listOf<Attempt>(Attempt.Failed), harness.results)
    }

    @Test
    fun stalemateReachesADrawGoalButNotACheckmateGoal() = runTest {
        for ((goal, isAchieved) in listOf(Goal.DRAW to true, Goal.CHECKMATE to false)) {
            val harness = harness("k7/8/1K6/8/8/8/8/2Q5 w - - 0 1", goal = goal)
            harness.play("c1c7")
            assertEquals(GameEnd.STALEMATE, harness.state.outcome?.end)
            assertEquals(isAchieved, harness.state.outcome?.goalAchieved)
        }
    }

    @Test
    fun opponentStartsWhenThePlayerHasTheOtherSide() = runTest {
        val harness = harness(MATE_IN_TWO, 0 to "f6f7", player = Side.BLACK)
        harness.act(PracticeUiAction.Begin)
        assertEquals(Side.BLACK, harness.state.board.sideToMove)
        assertEquals(listOf("Kf7"), harness.sans)
    }

    @Test
    fun asksOnceBeforeSolvingATrivialPosition() = runTest {
        val harness = harness(ALMOST_TRIVIAL, 1 to "h8h7", 3 to "h7h8")
        harness.play("g1g2")
        assertTrue(harness.state.isAskingToSolveTrivialPosition)
        assertFalse(harness.state.canMove)
        assertTrue(harness.state.legalMoves.isEmpty())
        harness.act(PracticeUiAction.AnswerTrivialSolve(isAccepted = false))
        harness.play("g2g1")
        assertFalse(harness.state.isAskingToSolveTrivialPosition)
        assertEquals(4, harness.state.line.size)
    }

    @Test
    fun automaticTrivialSolveStillCounts() = runTest {
        val harness = harness(
            ALMOST_TRIVIAL, 1 to "h8h7", 2 to "f6f7", 3 to "h7h6", 4 to "g2g6",
            settings = PracticeSettings(useTablebase = false, trivialPositions = TrivialPositions.SOLVE),
        )
        harness.play("g1g2")
        assertEquals(true, harness.state.outcome?.goalAchieved)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 5)), harness.results)
    }

    @Test
    fun manualModeLetsThePlayerMoveBothSides() = runTest {
        val harness = harness(MATE_IN_TWO)
        harness.act(PracticeUiAction.SetManual(true))
        harness.play("f6f7", "h8h7", "g1h1")
        assertEquals(GameEnd.CHECKMATE, harness.state.outcome?.end)
        assertTrue(harness.results.isEmpty())
    }

    @Test
    fun exploringKeepsBothLines() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        harness.play("f6f7")
        harness.act(PracticeUiAction.GoToStart)
        harness.play("g1g7")
        val move = harness.state.line.single()
        assertEquals(listOf("Kf7", "Qg7#"), move.alternatives.map { it.played.san })
    }

    @Test
    fun warnsWhenTheWinIsGone() = runTest {
        val harness = harness(ALMOST_TRIVIAL, 1 to "h8h7", score = EngineScore.Centipawns(0))
        harness.play("g1e3")
        assertEquals(listOf<PracticeNotice>(PracticeNotice.WinNoLongerForced), harness.notices)
    }

    @Test
    fun engineFailureHandsThePositionBack() = runTest {
        val harness = harness(MATE_IN_TWO)
        harness.play("f6f7")
        assertEquals(listOf<PracticeNotice>(PracticeNotice.EngineFailed), harness.notices)
        assertEquals(PracticeActivity.IDLE, harness.state.activity)
    }

    @Test
    fun restartClearsEverything() = runTest {
        val harness = harness(MATE_IN_TWO, 0 to "f6f7", 1 to "h8h7")
        harness.act(PracticeUiAction.RequestHint)
        harness.play("f6f7")
        harness.act(PracticeUiAction.Restart)
        assertTrue(harness.state.line.isEmpty() && harness.state.hint == null && !harness.state.isAssisted)
        harness.play("f6f7", "g1h1")
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 3)), harness.results)
    }

    // The tests above come from the Swift version. The rest cover what the store adds.

    @Test
    fun actionTakesEffectBeforeItReturns() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7", pace = 450.milliseconds)
        assertTrue(Move.of("f6f7")!! in harness.state.legalMoves)
        harness.store.onAction(PracticeUiAction.Play(Move.of("f6f7")!!))
        assertEquals(listOf("Kf7"), harness.sans)
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        assertTrue(harness.state.legalMoves.isEmpty())
        harness.settle()
        assertEquals("h8h7", harness.state.lastMove?.uci)
    }

    @Test
    fun repliesAppearAtAPaceButHintsAtOnce() = runTest {
        val harness = harness(MATE_IN_TWO, 0 to "f6f7", 1 to "h8h7", pace = 450.milliseconds)
        harness.store.onAction(PracticeUiAction.RequestHint)
        runCurrent()
        assertEquals("f6f7", harness.state.hint?.uci)

        harness.store.onAction(PracticeUiAction.Play(Move.of("f6f7")!!))
        advanceTimeBy(449.milliseconds)
        assertEquals(listOf("Kf7"), harness.sans)
        advanceTimeBy(2.milliseconds)
        assertEquals(listOf("Kf7", "Kh7"), harness.sans)
    }

    @Test
    fun steppingThroughTheLineMovesTheIndex() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        harness.play("f6f7", "g1h1")
        val moves = harness.state.line
        assertEquals(2, harness.state.currentIndex)

        harness.act(PracticeUiAction.StepBack)
        assertEquals(1, harness.state.currentIndex)
        assertEquals(moves, harness.state.line)
        assertTrue(harness.state.canStepBack && harness.state.canStepForward)
        assertNull(harness.state.outcome)

        harness.act(PracticeUiAction.GoToMove(moves[0].id))
        assertEquals(0, harness.state.currentIndex)
        harness.act(PracticeUiAction.GoToStart)
        assertEquals(-1, harness.state.currentIndex)
        assertNull(harness.state.lastMove)
        assertFalse(harness.state.canStepBack)
        harness.act(PracticeUiAction.GoToEnd)
        assertEquals(GameEnd.CHECKMATE, harness.state.end)
        assertFalse(harness.state.canStepForward || harness.state.canMove)

        harness.act(PracticeUiAction.RemoveMove(moves[1].id))
        assertEquals(listOf("Kf7"), harness.sans)
    }

    @Test
    fun filtersLegalMovesBySquare() = runTest {
        val state = harness("8/4P1k1/8/8/8/8/8/4K3 w - - 0 1").state
        assertEquals(listOf("e7e8q", "e7e8r", "e7e8b", "e7e8n"), state.legalMoves(Square.of("e7")!!).map { it.uci })
        assertTrue(state.legalMoves(Square.of("g7")!!).isEmpty())
    }

    @Test
    fun changingARuleAppliesToTheGameInProgress() = runTest {
        val harness = harness("8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1")
        harness.act(PracticeUiAction.SetManual(true))
        harness.play("c1d1", "d7e7", "d1c1", "e7d7", "c1d1", "d7e7", "d1c1", "e7d7")
        assertEquals(GameEnd.THREEFOLD_REPETITION, harness.state.end)
        harness.settings.setPractice(harness.settings.settings.value.practice.copy(countsRepetition = false))
        runCurrent()
        assertNull(harness.state.end)
        assertTrue(harness.state.canMove)
    }

    @Test
    fun stopsAskingAnUnreachableTablebase() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7", 3 to "h7h8", settings = PracticeSettings())
        harness.play("f6f7", "g1g2")
        assertEquals(1, harness.notices.count { it == PracticeNotice.TablebaseUnavailable })
        assertEquals(4, harness.sans.size)
    }

    @Test
    fun stoppingAnAutomaticSolveKeepsItStopped() = runTest {
        val solving = PracticeSettings(useTablebase = false, trivialPositions = TrivialPositions.SOLVE)
        val harness = harness(
            ALMOST_TRIVIAL, 1 to "h8h7", 2 to "f6f7", 3 to "h7h8", 4 to "g2g7",
            pace = 450.milliseconds, settings = solving,
        )
        harness.store.onAction(PracticeUiAction.Play(Move.of("g1g2")!!))
        assertEquals(PracticeActivity.SOLVING, harness.state.activity)
        // The opponent still replies, but then it is the player's turn.
        harness.act(PracticeUiAction.Stop)
        assertEquals(listOf("Qxg2", "Kh7"), harness.sans)
        harness.play("g2g1")
        assertEquals(4, harness.sans.size)
        assertNull(harness.state.outcome)
        assertTrue(harness.results.isEmpty())

        // A restart is a new attempt.
        harness.act(PracticeUiAction.Restart)
        harness.play("g1g2")
        assertEquals(GameEnd.CHECKMATE, harness.state.outcome?.end)
    }

    @Test
    fun stoppingAnAcceptedSolveKeepsItStopped() = runTest {
        val harness = harness(ALMOST_TRIVIAL, 1 to "h8h7", 3 to "h7h8", 4 to "g1g7", pace = 450.milliseconds)
        harness.play("g1g2")
        harness.store.onAction(PracticeUiAction.AnswerTrivialSolve(isAccepted = true))
        harness.act(PracticeUiAction.Stop)
        harness.settings.setPractice(PracticeSettings(useTablebase = false, trivialPositions = TrivialPositions.SOLVE))
        harness.play("g2g1")
        assertEquals(4, harness.sans.size)
    }

    @Test
    fun stoppingAHintDoesNotMakeTheOpponentMove() = runTest {
        val engine = FakePlatformEngine()
        val harness = Harness(this, MATE_IN_TWO, PlatformChessEngine(engine))
        harness.act(PracticeUiAction.SetManual(true))
        harness.play("f6f7")
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.StepForward)
        harness.store.onAction(PracticeUiAction.SetManual(false))
        runCurrent()
        engine.searches.single().completion.failed()
        harness.settle()
        assertTrue(harness.state.canRequestReply)

        harness.store.onAction(PracticeUiAction.RequestHint)
        runCurrent()
        assertEquals(PracticeActivity.FINDING_HINT, harness.state.activity)
        harness.act(PracticeUiAction.Stop)
        assertEquals(2, engine.searches.size)
        assertTrue(harness.state.canRequestReply)
    }

    @Test
    fun helpCountsOnlyOnceItArrives() = runTest {
        val replies = arrayOf(0 to "f6f7", 1 to "h8h7", 2 to "g1h1")
        val harness = harness(MATE_IN_TWO, *replies, pace = 450.milliseconds)
        for (action in listOf(PracticeUiAction.RequestHint, PracticeUiAction.Solve)) {
            harness.store.onAction(action)
            harness.act(PracticeUiAction.Stop)
            assertFalse(harness.state.isAssisted, "$action was stopped in time")
        }
        harness.play("f6f7", "g1h1")
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 3)), harness.results)

        harness.act(PracticeUiAction.Restart)
        harness.act(PracticeUiAction.Solve)
        assertEquals(true, harness.state.outcome?.isAssisted)
        assertEquals(1, harness.results.size)
    }

    @Test
    fun failedHelpDoesNotCount() = runTest {
        val harness = harness(MATE_IN_TWO)
        harness.act(PracticeUiAction.RequestHint)
        harness.act(PracticeUiAction.Solve)
        assertEquals(2, harness.notices.count { it == PracticeNotice.EngineFailed })
        assertFalse(harness.state.isAssisted)
    }

    @Test
    fun outcomeGoesAwayWhenPlayGoesOn() = runTest {
        fun repeated(): Harness {
            val harness = harness("8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", 8 to "c1d1", 9 to "d7e7")
            harness.act(PracticeUiAction.SetManual(true))
            harness.play("c1d1", "d7e7", "d1c1", "e7d7", "c1d1", "d7e7", "d1c1", "e7d7")
            assertEquals(GameEnd.THREEFOLD_REPETITION, harness.state.outcome?.end)
            harness.settings.setPractice(PracticeSettings(useTablebase = false, countsRepetition = false))
            runCurrent()
            return harness
        }

        val played = repeated()
        played.play("c1e3")
        assertNull(played.state.outcome)

        val hinted = repeated()
        hinted.store.onAction(PracticeUiAction.RequestHint)
        assertNull(hinted.state.outcome)
    }

    @Test
    fun opponentCanBeAskedToMoveAfterSteppingBack() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        assertFalse(harness.state.canRequestReply, "it is the player's turn")
        harness.play("f6f7")
        harness.act(PracticeUiAction.StepBack)
        assertTrue(harness.state.canRequestReply && harness.state.canMove)

        harness.store.onAction(PracticeUiAction.RequestReply)
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        assertFalse(harness.state.canRequestReply, "the opponent is already thinking")
        harness.settle()
        assertEquals(listOf("Kf7", "Kh7"), harness.sans)
        assertEquals(1, harness.state.currentIndex)

        // Asking is not help, so the result still counts.
        harness.play("g1h1")
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 3)), harness.results)
        assertFalse(harness.state.canRequestReply, "the game is over")
    }

    @Test
    fun opponentCanBeAskedAgainAfterAFailure() = runTest {
        val engine = ScriptedEngine(mutableMapOf())
        val harness = Harness(this, MATE_IN_TWO, engine)
        harness.play("f6f7")
        assertEquals(listOf<PracticeNotice>(PracticeNotice.EngineFailed), harness.notices)
        assertTrue(harness.state.canRequestReply)
        engine.replies[1] = "h8h7"
        harness.act(PracticeUiAction.RequestReply)
        assertEquals(listOf("Kf7", "Kh7"), harness.sans)
        assertFalse(harness.state.isAssisted)
    }

    @Test
    fun playerCanMoveForTheOpponentInstead() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        harness.play("f6f7")
        harness.act(PracticeUiAction.StepBack)
        harness.play("h8h7")
        assertTrue(harness.state.isAssisted)
    }

    @Test
    fun noReplyIsOfferedInManualMode() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        harness.act(PracticeUiAction.SetManual(true))
        harness.play("f6f7")
        assertFalse(harness.state.canRequestReply)
        harness.act(PracticeUiAction.RequestReply)
        assertEquals(listOf("Kf7"), harness.sans)
    }

    @Test
    fun restartTriesTheTablebaseAgain() = runTest {
        val tablebase = FakeTablebase()
        val engine = ScriptedEngine(mutableMapOf(1 to "h8g8"))
        val harness = Harness(this, ALMOST_TRIVIAL, engine, tablebase = tablebase, settings = PracticeSettings())
        harness.play("g1e3")
        assertEquals("h8g8", harness.state.lastMove?.uci)
        assertTrue(PracticeNotice.TablebaseUnavailable in harness.notices)

        tablebase.result = TablebaseResult("draw", moves = listOf(Candidate("h8h7", "draw")))
        harness.act(PracticeUiAction.Restart)
        harness.play("g1e3")
        assertEquals("h8h7", harness.state.lastMove?.uci)
    }

    @Test
    fun returnsToATablebaseThatOnlyWantedSilence() = runTest {
        val tablebase = FakeTablebase(TablebaseResult("draw", moves = listOf(Candidate("h8h7", "draw"))))
        val engine = ScriptedEngine(mutableMapOf(1 to "h8g8"))
        val harness = Harness(this, ALMOST_TRIVIAL, engine, tablebase = tablebase, settings = PracticeSettings())
        tablebase.isSilent = true
        harness.play("g1e3")
        assertEquals("h8g8", harness.state.lastMove?.uci)
        assertFalse(PracticeNotice.TablebaseUnavailable in harness.notices)

        tablebase.isSilent = false
        harness.act(PracticeUiAction.Restart)
        harness.play("g1e3")
        assertEquals("h8h7", harness.state.lastMove?.uci)
    }

    @Test
    fun playsTheTablebaseMoveWithoutAskingTheEngine() = runTest {
        val engine = FakePlatformEngine()
        val harness = Harness(
            this, ALMOST_TRIVIAL, PlatformChessEngine(engine),
            tablebase = FakeTablebase(TablebaseResult("draw", moves = listOf(Candidate("h8h7", "draw")))),
            settings = PracticeSettings(),
        )
        harness.play("g1e3")
        assertEquals("h8h7", harness.state.lastMove?.uci)
        assertEquals(listOf<PracticeNotice>(PracticeNotice.WinNoLongerForced), harness.notices)
        assertTrue(engine.searches.isEmpty())
    }

    @Test
    fun stoppingOrLeavingCancelsTheSearch() = runTest {
        val engine = FakePlatformEngine()
        val harness = Harness(this, MATE_IN_TWO, PlatformChessEngine(engine))
        harness.store.onAction(PracticeUiAction.Solve)
        runCurrent()
        assertEquals(PracticeActivity.SOLVING, harness.state.activity)
        harness.act(PracticeUiAction.Stop)
        assertEquals(listOf(1), engine.searches.map { it.cancellations })
        assertTrue(harness.state.canMove)

        harness.store.onAction(PracticeUiAction.Play(Move.of("f6f7")!!))
        runCurrent()
        assertEquals(listOf("f6f7"), engine.searches.last().moves)
        harness.store.dispose()
        assertEquals(listOf(1, 1), engine.searches.map { it.cancellations })
        engine.searches.last().completion.found("h8h7")
        runCurrent()
        assertEquals(listOf("Kf7"), harness.sans)
    }

    @Test
    fun refusesAnUnplayablePosition() = runTest {
        assertFailsWith<FenException> { harness("8/8/8/8/8/8/2K5/2Q5 w - - 0 1") }
    }

    @Test
    fun puzzleHasToBeSolvedInItsNumberOfMoves() {
        assertEquals(Challenge("fen", Goal.CHECKMATE, mateIn = 3, moveLimit = 3), Challenge(puzzle = "fen", mateIn = 3))
    }
}
