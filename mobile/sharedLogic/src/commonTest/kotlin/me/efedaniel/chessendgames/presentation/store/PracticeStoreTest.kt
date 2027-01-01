package me.efedaniel.chessendgames.presentation.store

import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.local.PlatformChessEngine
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
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeNotice
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.presentation.state.PracticeUiEvent
import me.efedaniel.chessendgames.testutil.FakePlatformEngine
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
    ) = PracticeHarness(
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
    fun repetitionReachesADrawGoalWhileItCounts() = runTest {
        val replies = arrayOf(1 to "h8g8", 3 to "g8h8", 5 to "h8g8", 7 to "g8h8")
        val harness = harness(BLOCKED, *replies, goal = Goal.DRAW)
        harness.play("a1b1", "b1a1", "a1b1")
        assertTrue(harness.store.pgn.endsWith("3. Kb1 Kg8 *"), harness.store.pgn)
        harness.play("b1a1")
        assertTrue(harness.store.pgn.endsWith("4. Ka1 Kh8 1/2-1/2"), harness.store.pgn)
        val outcome = assertNotNull(harness.state.outcome)
        assertEquals(GameEnd.THREEFOLD_REPETITION, outcome.end)
        assertTrue(outcome.goalAchieved && !outcome.isAssisted)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 8)), harness.results)

        val settings = PracticeSettings(useTablebase = false, countsRepetition = false)
        val goesOn = harness(BLOCKED, *replies, goal = Goal.DRAW, settings = settings)
        goesOn.play("a1b1", "b1a1", "a1b1", "b1a1")
        assertNull(goesOn.state.end)
        assertTrue(goesOn.state.canMove)
    }

    @Test
    fun aDrawIsPlayedUntilFiftyMoves() = runTest {
        val replies = (0..<50).associate { it * 2 + 1 to if (it % 2 == 0) "h8g8" else "g8h8" }
        val harness = PracticeHarness(
            this, BLOCKED, ScriptedEngine(replies.toMutableMap(), EngineScore.Centipawns(0)), Goal.DRAW,
            tablebase = FakeTablebase(TablebaseResult("draw", moves = emptyList())),
            settings = PracticeSettings(countsRepetition = false),
        )
        for (number in 1..50) {
            assertTrue(harness.state.canMove, "before move $number")
            harness.play(if (number % 2 == 1) "a1b1" else "b1a1")
        }
        assertEquals(GameEnd.FIFTY_MOVES, harness.state.outcome?.end)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 100)), harness.results)
        assertTrue(harness.events.all { it is PracticeUiEvent.Moved || it is PracticeUiEvent.Finished })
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
        assertEquals(PracticeUiEvent.Asked, harness.events.last())
        assertFalse(harness.state.canMove)
        assertTrue(harness.state.legalMoves.isEmpty())
        harness.act(PracticeUiAction.AnswerTrivialSolve(isAccepted = false))
        harness.play("g2g1")
        assertFalse(harness.state.isAskingToSolveTrivialPosition)
        assertEquals(1, harness.events.count { it == PracticeUiEvent.Asked })
        assertEquals(4, harness.state.line.size)
    }

    @Test
    fun nothingElseWorksUntilTheAnswer() = runTest {
        val harness = harness(ALMOST_TRIVIAL, 1 to "h8h7", 3 to "h7h8")
        harness.play("g1g2")
        val asked = harness.state
        assertTrue(asked.isAskingToSolveTrivialPosition)
        val ignored = listOf(
            PracticeUiAction.StepBack, PracticeUiAction.GoToStart, PracticeUiAction.RemoveMove(asked.line.first().id),
            PracticeUiAction.RequestHint, PracticeUiAction.Solve, PracticeUiAction.RequestReply, PracticeUiAction.Stop,
            PracticeUiAction.Play(Move.of("h8h7")!!),
        )
        for (action in ignored) {
            harness.act(action)
            assertEquals(asked, harness.state, "$action")
        }

        // Only restarting does, and the next attempt asks again.
        harness.act(PracticeUiAction.Restart)
        assertFalse(harness.state.isAskingToSolveTrivialPosition)
        assertTrue(harness.state.canMove && harness.state.line.isEmpty())
        harness.play("g1g2")
        assertTrue(harness.state.isAskingToSolveTrivialPosition)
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
    fun theDoubleStepBeforeTheStartIsShownButNotPlayed() = runTest {
        val harness = harness("4k3/8/8/2pP4/8/8/8/4K3 w - c6 0 1", 1 to "e8d8")
        val step = Move(Square(2, 6), Square(2, 4))
        fun assertAtTheStart() {
            assertEquals(step, harness.state.stepBeforeStart)
            assertEquals(step, harness.state.lastMove)
            assertEquals(-1, harness.state.currentIndex)
            assertFalse(harness.state.canStepBack)
            assertFalse("c5" in harness.store.pgn.substringAfterLast(']'), harness.store.pgn)
        }
        assertAtTheStart()
        assertTrue(harness.state.line.isEmpty())

        harness.play("d5c6")
        assertNull(harness.state.stepBeforeStart)
        assertEquals("e8d8", harness.state.lastMove?.uci)
        assertTrue(harness.store.pgn.endsWith("\n1. dxc6 Kd8 *"), harness.store.pgn)
        harness.act(PracticeUiAction.StepBack)
        assertEquals("d5c6", harness.state.lastMove?.uci)
        harness.act(PracticeUiAction.StepBack)
        assertAtTheStart()
        assertEquals(listOf("dxc6", "Kd8"), harness.state.line.map { it.played.san })
        harness.act(PracticeUiAction.StepForward)
        assertNull(harness.state.stepBeforeStart)
        harness.act(PracticeUiAction.Restart)
        assertAtTheStart()
    }

    @Test
    fun aDoubleStepDuringTheGameIsAMoveLikeAnyOther() = runTest {
        val harness = harness("4k3/2p5/8/3P4/8/8/8/4K3 w - - 0 1", 1 to "c7c5")
        assertNull(harness.state.lastMove)
        harness.play("e1e2")
        // White can take en passant now, but the step belongs to the game.
        assertTrue("d5c6" in harness.state.legalMoves.map { it.uci })
        assertNull(harness.state.stepBeforeStart)
        assertEquals("c7c5", harness.state.lastMove?.uci)
        assertEquals(listOf("Ke2", "c5"), harness.state.line.map { it.played.san })
    }

    @Test
    fun aDoubleStepIsShownOnlyWhenItCanBeAnswered() = runTest {
        fun step(fen: String) = harness(fen).state.stepBeforeStart?.uci
        assertEquals("d2d4", step("4k3/8/8/8/2pP4/8/8/4K3 b - d3 0 1"))
        // Nobody can take, the pawn is pinned, or the king has to leave a check first.
        assertNull(step("4k3/8/8/2p5/8/8/8/4K3 w - c6 0 1"))
        assertNull(step("3rk3/8/8/2pP4/8/8/8/3K4 w - c6 0 1"))
        assertNull(step("4k3/8/8/2pP4/8/8/8/r3K3 w - c6 0 1"))
        // Without the square in the FEN, or when no pawn can have made the step.
        assertNull(step("4k3/8/8/2pP4/8/8/8/4K3 w - - 0 1"))
        assertNull(step("4k3/2n5/8/2pP4/8/8/8/4K3 w - c6 0 1"))
        assertNull(step("4k3/8/2n5/2pP4/8/8/8/4K3 w - c6 0 1"))
        assertNull(harness("4k3/8/8/2pP4/8/8/8/4K3 w - - 0 1").state.lastMove)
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

    private fun TestScope.solvingHarness() = harness(
        ALMOST_TRIVIAL, 1 to "h8h7", 2 to "f6f7", 3 to "h7h8", 4 to "g2g7", pace = 450.milliseconds,
        settings = PracticeSettings(useTablebase = false, trivialPositions = TrivialPositions.SOLVE),
    )

    private fun TestScope.pass(time: Duration) {
        advanceTimeBy(time)
        runCurrent()
    }

    /** The board has been covered. The finish waits with these moves, and goes on at its usual pace afterwards. */
    private fun TestScope.finishesOnlyInSight(harness: PracticeHarness, vararg moves: String) {
        pass(60_000.milliseconds)
        assertEquals(moves.toList(), harness.sans)
        assertEquals(PracticeActivity.SOLVING, harness.state.activity)
        assertNull(harness.state.outcome)

        harness.begin(PracticeUiAction.SetCovered(false))
        pass(449.milliseconds)
        assertEquals(moves.size, harness.sans.size)
        pass(1.milliseconds)
        assertEquals(moves.size + 1, harness.sans.size)
        harness.settle()
        assertEquals(listOf("Qxg2", "Kh7", "Kf7", "Kh8", "Qg7#"), harness.sans)
        assertFalse(harness.state.isAssisted)
    }

    @Test
    fun anAutomaticSolveDoesNotBeginWhileTheBoardIsCovered() = runTest {
        val harness = solvingHarness()
        // Moving both sides keeps the app from solving, until the opponent has replied.
        harness.begin(PracticeUiAction.SetManual(true))
        harness.begin(PracticeUiAction.Play(Move.of("g1g2")!!))
        harness.begin(PracticeUiAction.SetManual(false))
        harness.begin(PracticeUiAction.SetCovered(true))
        finishesOnlyInSight(harness, "Qxg2", "Kh7")
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 5)), harness.results)
    }

    @Test
    fun anAutomaticSolveDoesNotBeginAgainWhileTheBoardIsCovered() = runTest {
        val harness = solvingHarness()
        harness.play("g1g2")
        repeat(4) { harness.act(PracticeUiAction.StepBack) }
        assertTrue(harness.state.canRequestReply)
        harness.begin(PracticeUiAction.RequestReply)
        harness.begin(PracticeUiAction.SetCovered(true))
        pass(60_000.milliseconds)
        assertEquals(1, harness.state.currentIndex)
        assertEquals(PracticeActivity.SOLVING, harness.state.activity)

        harness.begin(PracticeUiAction.SetCovered(false))
        harness.settle()
        assertEquals(GameEnd.CHECKMATE, harness.state.outcome?.end)
    }

    @Test
    fun anAutomaticSolveThatHasBegunWaitsWhileTheBoardIsCovered() = runTest {
        val harness = solvingHarness()
        harness.begin(PracticeUiAction.Play(Move.of("g1g2")!!))
        pass(450.milliseconds + 449.milliseconds)
        // The next move was about to come.
        harness.begin(PracticeUiAction.SetCovered(true))
        finishesOnlyInSight(harness, "Qxg2", "Kh7")
    }

    @Test
    fun aSolveThatWaitsForTheBoardCanBeEnded() = runTest {
        for (action in listOf(PracticeUiAction.Stop, PracticeUiAction.Restart)) {
            val harness = solvingHarness()
            harness.begin(PracticeUiAction.Play(Move.of("g1g2")!!))
            pass(450.milliseconds)
            harness.begin(PracticeUiAction.SetCovered(true))
            harness.act(action)
            harness.act(PracticeUiAction.SetCovered(false))
            assertEquals(if (action == PracticeUiAction.Stop) 2 else 0, harness.sans.size, "$action")
            assertTrue(harness.state.canMove)
        }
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
        val harness = PracticeHarness(this, MATE_IN_TWO, PlatformChessEngine(engine))
        harness.act(PracticeUiAction.SetManual(true))
        harness.play("f6f7")
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.StepForward)
        harness.store.onAction(PracticeUiAction.SetManual(false))
        runCurrent()
        engine.searches.single().completion.failed()
        harness.settle()
        assertTrue(harness.state.canRequestReply)

        harness.act(PracticeUiAction.SetManual(true))
        harness.store.onAction(PracticeUiAction.RequestHint)
        runCurrent()
        assertEquals(PracticeActivity.FINDING_HINT, harness.state.activity)
        harness.act(PracticeUiAction.Stop)
        assertEquals(2, engine.searches.size)
        assertEquals(listOf("Kf7"), harness.sans)
    }

    @Test
    fun aHintForTheOpponentEndsWithMovingBothSides() = runTest {
        val engine = FakePlatformEngine()
        val harness = PracticeHarness(this, MATE_IN_TWO, PlatformChessEngine(engine))
        harness.act(PracticeUiAction.SetManual(true))
        harness.play("f6f7")
        harness.store.onAction(PracticeUiAction.RequestHint)
        runCurrent()
        assertEquals(PracticeActivity.FINDING_HINT, harness.state.activity)
        harness.store.onAction(PracticeUiAction.SetManual(false))
        runCurrent()
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        assertFalse(harness.state.isAssisted)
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

    /** Quick, which is weaker than what a hint is given. */
    private val quick = PracticeSettings(useTablebase = false, searchDepth = 12, searchSeconds = 1)
    private val reply = SearchLimit(depth = 12, milliseconds = 1000)

    @Test
    fun helpDoesNotDependOnTheOpponentsStrength() = runTest {
        val engine = ScriptedEngine(mutableMapOf(0 to "f6f7", 1 to "h8h7", 2 to "g1h1"), EngineScore.Mate(1))
        val harness = PracticeHarness(this, MATE_IN_TWO, engine, settings = quick)
        val help = SearchLimit(depth = 20, milliseconds = 8000, enough = EngineScore.Centipawns(200))
        harness.act(PracticeUiAction.RequestHint)
        assertEquals(listOf(help), engine.limits)
        harness.play("f6f7")
        assertEquals(listOf(help, reply), engine.limits)

        harness.act(PracticeUiAction.Restart)
        engine.limits.clear()
        harness.act(PracticeUiAction.Solve)
        assertEquals(listOf(help, reply, help), engine.limits)

        // On the opponent's turn it is their move that is looked for.
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.SetManual(true))
        engine.limits.clear()
        harness.act(PracticeUiAction.RequestHint)
        assertEquals(listOf(reply), engine.limits)
    }

    @Test
    fun helpLooksForWhatTheGoalNeeds() = runTest {
        suspend fun PracticeHarness.enough(engine: ScriptedEngine): EngineScore? {
            act(PracticeUiAction.RequestHint)
            return engine.limits.last().enough
        }
        val draw = ScriptedEngine(mutableMapOf(0 to "a1b1"))
        assertEquals(EngineScore.Centipawns(-100), PracticeHarness(this, BLOCKED, draw, Goal.DRAW).enough(draw))

        // A puzzle has to be solved in time, and what is left of it gets less with every move.
        val engine = ScriptedEngine(mutableMapOf(0 to "f6f7", 1 to "h8h7", 2 to "g1h1", 3 to "h7h6", 4 to "h1h2"))
        val puzzle = PracticeHarness(this, MATE_IN_TWO, engine, moveLimit = 2)
        assertEquals(EngineScore.Mate(2), puzzle.enough(engine))
        puzzle.play("f6f7")
        assertEquals(EngineScore.Mate(1), puzzle.enough(engine))
        // Too late, so any win will do.
        puzzle.play("g1g2")
        assertEquals(EngineScore.Centipawns(200), puzzle.enough(engine))
    }

    @Test
    fun helpTakesLessTimeOnceTheGoalIsOutOfSight() = runTest {
        val engine = ScriptedEngine(mutableMapOf(0 to "a1b1", 1 to "h8g8", 2 to "b1a1", 3 to "g8h8", 4 to "a1b1"))
        engine.score = EngineScore.Centipawns(0)
        val harness = PracticeHarness(this, BLOCKED, engine)
        fun seconds(): Int {
            harness.act(PracticeUiAction.RequestHint)
            return engine.limits.last().milliseconds / 1000
        }
        assertEquals(listOf(8, 2, 2), List(3) { seconds() })
        harness.play("a1b1")
        assertEquals(2, seconds())
        // The opponent has made a mistake.
        engine.score = EngineScore.Centipawns(200)
        assertEquals(listOf(2, 8), List(2) { seconds() })

        // Somewhere else the goal may still be there.
        for (action in listOf(PracticeUiAction.GoToStart, PracticeUiAction.GoToEnd, PracticeUiAction.Restart)) {
            engine.score = EngineScore.Centipawns(0)
            assertEquals(listOf(8, 2), List(2) { seconds() }, "before $action")
            harness.act(action)
        }
        assertEquals(8, seconds())
    }

    @Test
    fun aPuzzleThatIsTooLateTakesLessTimeWithTheTablebaseToo() = runTest {
        // Both moves win, but the tablebase does not know how soon.
        val wins = TablebaseResult("win", moves = listOf(Candidate("f6f7", "loss"), Candidate("g1g2", "loss")))
        val engine = ScriptedEngine(mutableMapOf(0 to "f6f7"), EngineScore.Mate(3))
        val harness = PracticeHarness(
            this, MATE_IN_TWO, engine, moveLimit = 2, tablebase = FakeTablebase(wins), settings = PracticeSettings(),
        )
        repeat(2) { harness.act(PracticeUiAction.RequestHint) }
        assertEquals(listOf(8000, 2000), engine.limits.map { it.milliseconds })
        assertEquals(setOf<EngineScore?>(EngineScore.Mate(2)), engine.limits.map { it.enough }.toSet())
    }

    @Test
    fun finishingAnEasyWinHasItsOwnLimit() = runTest {
        val replies = mutableMapOf(1 to "h8h7", 2 to "g2g7")
        val engine = ScriptedEngine(replies)
        val harness = PracticeHarness(this, ALMOST_TRIVIAL, engine, settings = quick)
        harness.play("g1g2")
        assertTrue(harness.state.isAskingToSolveTrivialPosition)
        harness.act(PracticeUiAction.AnswerTrivialSolve(isAccepted = true))
        assertEquals(listOf("Qxg2", "Kh7", "Qg7#"), harness.sans)
        // For the moves of both sides.
        assertEquals(List(2) { SearchLimit(depth = 60, milliseconds = 1000) }, engine.limits)
    }

    @Test
    fun helpBeginsWithTheKnownFirstMove() = runTest {
        // Left to itself, the engine would start with another move.
        val engine = ScriptedEngine(mutableMapOf(0 to "g1h1", 1 to "h8h7", 2 to "g1h1"))
        val harness = PracticeHarness(this, MATE_IN_TWO, engine, firstMove = "f6f7")
        harness.act(PracticeUiAction.RequestHint)
        assertEquals("f6f7", harness.state.hint?.uci)
        assertTrue(harness.state.isAssisted)
        assertTrue(engine.limits.isEmpty())
        harness.act(PracticeUiAction.Solve)
        assertEquals(listOf("Kf7", "Kh7", "Qh1#"), harness.sans)

        // Also after coming back to the start, and never for the opponent.
        harness.act(PracticeUiAction.GoToStart)
        harness.act(PracticeUiAction.RequestHint)
        assertEquals("f6f7", harness.state.hint?.uci)
        val black = PracticeHarness(this, MATE_IN_TWO, engine, player = Side.BLACK, firstMove = "f6f7")
        black.act(PracticeUiAction.Begin)
        assertEquals(listOf("Qh1+"), black.sans)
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
        fun repeated(): PracticeHarness {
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
        assertTrue(harness.state.canRequestReply)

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
        val harness = PracticeHarness(this, MATE_IN_TWO, engine)
        harness.play("f6f7")
        assertEquals(listOf<PracticeNotice>(PracticeNotice.EngineFailed), harness.notices)
        assertTrue(harness.state.canRequestReply)
        engine.replies[1] = "h8h7"
        harness.act(PracticeUiAction.RequestReply)
        assertEquals(listOf("Kf7", "Kh7"), harness.sans)
        assertFalse(harness.state.isAssisted)
    }

    @Test
    fun onlyMovingBothSidesLetsThePlayerMoveForTheOpponent() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7")
        harness.play("f6f7")
        harness.act(PracticeUiAction.StepBack)
        assertFalse(harness.state.canMove || harness.state.canRequestHint)
        assertTrue(harness.state.legalMoves.isEmpty())
        harness.act(PracticeUiAction.Play(Move.of("h8h7")!!))
        harness.act(PracticeUiAction.RequestHint)
        assertEquals(0, harness.state.currentIndex)
        assertFalse(harness.state.isAssisted)

        harness.act(PracticeUiAction.SetManual(true))
        assertTrue(harness.state.canMove)
        harness.play("h8h7")
        assertEquals(1, harness.state.currentIndex)
        assertTrue(harness.state.isAssisted)
    }

    @Test
    fun solvingCanBeginOnTheOpponentsTurn() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7", 2 to "g1h1")
        harness.play("f6f7")
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.Solve)
        assertEquals(listOf("Kf7", "Kh7", "Qh1#"), harness.sans)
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
        val harness = PracticeHarness(
            this, ALMOST_TRIVIAL, engine, tablebase = tablebase, settings = PracticeSettings(),
        )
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
        val harness = PracticeHarness(
            this, ALMOST_TRIVIAL, engine, tablebase = tablebase, settings = PracticeSettings(),
        )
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
        val harness = PracticeHarness(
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
        val harness = PracticeHarness(this, MATE_IN_TWO, PlatformChessEngine(engine))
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

    private companion object {
        /** The pawns block each other, so the kings can walk about until a rule ends the game. */
        const val BLOCKED = "7k/8/8/4p3/4P3/8/8/K7 w - - 0 1"
    }
}
