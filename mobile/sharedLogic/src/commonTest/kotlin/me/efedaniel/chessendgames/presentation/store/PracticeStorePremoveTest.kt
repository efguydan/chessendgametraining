package me.efedaniel.chessendgames.presentation.store

import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.local.PlatformChessEngine
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.GameEnd
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.Side
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeNotice
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.presentation.state.PracticeUiEvent
import me.efedaniel.chessendgames.testutil.FakePlatformEngine
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/** 1. f4 Rg8+ and the king can go to f3, but the pawn cannot go to f5. */
private const val ROOK_ENDING = "5r2/8/2k5/8/8/6K1/5P2/3R4 w - - 0 1"

/** How long the opponent takes in these tests, and how long a reply is shown before a premove answers it. */
private val THINKING = 450.milliseconds
private val SHOWN = 560.milliseconds

class PracticeStorePremoveTest {
    private fun TestScope.harness(
        fen: String,
        vararg replies: Pair<Int, String>,
        goal: Goal = Goal.CHECKMATE,
        settings: PracticeSettings = PracticeSettings(useTablebase = false),
    ) = PracticeHarness(
        this, fen, ScriptedEngine(mutableMapOf(*replies), EngineScore.Mate(-9)), goal, pace = THINKING,
        settings = settings,
    )

    /** Plays the first move, and queues the others while the opponent is thinking. */
    private fun PracticeHarness.playAndQueue(move: String, vararg premoves: String) {
        begin(PracticeUiAction.Play(Move.of(move)!!))
        premoves.forEach { queue(it) }
    }

    private fun PracticeHarness.queue(uci: String) = begin(PracticeUiAction.Premove(Move.of(uci)!!))

    private val PracticeHarness.queued get() = state.premoves.map { it.san }

    /** Lets time pass, and what is due at its end happen. */
    private fun TestScope.pass(time: Duration) {
        advanceTimeBy(time)
        runCurrent()
    }

    // region Playing

    @Test
    fun aPremoveAnswersTheReplyOnceItHasBeenShown() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8", 3 to "g8f8")
        harness.playAndQueue("f2f4", "g3f3", "f3g4")
        assertEquals(listOf("f4"), harness.sans)
        assertEquals(listOf("Kf3", "Kg4"), harness.queued)

        pass(THINKING)
        assertEquals(listOf("f4", "Rg8+"), harness.sans)
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        assertEquals(listOf("Kf3", "Kg4"), harness.queued)

        pass(SHOWN - 1.milliseconds)
        assertEquals(2, harness.sans.size)
        pass(1.milliseconds)
        assertEquals(listOf("f4", "Rg8+", "Kf3"), harness.sans)
        assertEquals(listOf("Kg4"), harness.queued)

        harness.settle()
        assertEquals(listOf("f4", "Rg8+", "Kf3", "Rf8", "Kg4"), harness.sans)
        val moved = harness.events.filterIsInstance<PracticeUiEvent.Moved>()
        assertEquals(listOf(false, false, true, false, true), moved.map { it.isPremove })
        assertFalse(harness.state.isAssisted)
    }

    @Test
    fun premovesKeepTheirIdsWhileOthersArePlayed() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8", 3 to "g8f8")
        harness.playAndQueue("f2f4", "g3f3", "f3g4", "g4h5")
        val ids = harness.state.premoves.map { it.id }
        assertEquals(3, ids.toSet().size)
        pass(THINKING + SHOWN)
        assertEquals(ids.drop(1), harness.state.premoves.map { it.id })
    }

    @Test
    fun aWinByPremoveCountsLikeAnyOther() = runTest {
        val byHand = harness(MATE_IN_TWO, 1 to "h8h7")
        byHand.play("f6f7", "g1h1")
        val premoved = harness(MATE_IN_TWO, 1 to "h8h7")
        premoved.playAndQueue("f6f7", "g1h1", "h1h2")
        premoved.settle()

        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 3)), premoved.results)
        assertEquals(byHand.results, premoved.results)
        assertEquals(byHand.state.outcome, premoved.state.outcome)
        assertEquals(byHand.sans, premoved.sans)
        assertTrue(premoved.queued.isEmpty(), "nothing can follow a mate")
        assertTrue(premoved.events.last() is PracticeUiEvent.Finished)
    }

    @Test
    fun aPremoveThatIsNotPossibleClearsThemAll() = runTest {
        for (queue in listOf(listOf("f4f5"), listOf("f4f5", "g3f3"))) {
            val harness = harness(ROOK_ENDING, 1 to "f8g8")
            harness.playAndQueue("f2f4", *queue.toTypedArray())
            pass(THINKING)
            assertEquals(queue.size, harness.queued.size, "the reply is shown first")
            pass(SHOWN)
            assertTrue(harness.queued.isEmpty())
            assertEquals(listOf("f4", "Rg8+"), harness.sans)
            assertTrue(harness.state.canMove)
            val notice = harness.notices.last() as PracticeNotice.PremoveNotPossible
            assertEquals("f5" to queue.size, notice.premove.san to notice.count)
            // The player goes on by hand.
            harness.begin(PracticeUiAction.Play(Move.of("g3f3")!!))
            assertEquals("Kf3", harness.sans.last())
        }
    }

    @Test
    fun aCapturedPieceDoesNotMove() = runTest {
        // Black takes the rook. Its king now stands where the rook was going to leave from.
        val harness = harness("8/8/p7/8/8/6K1/2k2P2/3R4 w - - 0 1", 1 to "a6a5", 3 to "c2d1")
        harness.playAndQueue("f2f4", "g3g4", "d1d8")
        harness.settle()
        assertEquals(listOf("f4", "a5", "Kg4", "Kxd1"), harness.sans)
        assertEquals("Rd8", (harness.notices.last() as PracticeNotice.PremoveNotPossible).premove.san)
    }

    @Test
    fun aPremoveRecapturesOnTheSquareOfAnOwnPiece() = runTest {
        val harness = harness("8/8/2k5/8/5r2/8/3K1P2/4R3 w - - 0 1", 1 to "f4f2")
        harness.playAndQueue("e1e2", "e2f2")
        assertEquals(listOf("Rxf2"), harness.queued)
        harness.settle()
        assertEquals(listOf("Re2", "Rxf2", "Rxf2"), harness.sans.take(3))
    }

    @Test
    fun theOpponentCanStartTheGame() = runTest {
        val harness = PracticeHarness(
            this, ROOK_ENDING, ScriptedEngine(mutableMapOf(0 to "f2f4")), player = Side.BLACK, pace = THINKING,
        )
        harness.begin(PracticeUiAction.Begin)
        assertTrue(harness.state.possiblePremoves.all { harness.state.board[it.from]?.side == Side.BLACK })
        harness.queue("f8g8")
        pass(THINKING + SHOWN)
        assertEquals(listOf("f4", "Rg8+"), harness.sans)
    }

    // endregion

    // region Queueing

    @Test
    fun onlyAThinkingOpponentAllowsPremoves() = runTest {
        val harness = harness(MATE_IN_TWO, 0 to "f6f7", 1 to "h8h7", 2 to "g1h1")
        fun refuses(why: String) {
            assertTrue(harness.state.possiblePremoves.isEmpty(), why)
            harness.queue("g1h1")
            assertTrue(harness.queued.isEmpty(), why)
        }
        refuses("it is the player's turn")
        harness.store.onAction(PracticeUiAction.RequestHint)
        assertEquals(PracticeActivity.FINDING_HINT, harness.state.activity)
        assertTrue(harness.state.possiblePremoves.isEmpty(), "looking for a hint")
        harness.settle()
        harness.begin(PracticeUiAction.Solve)
        refuses("solving")
        harness.act(PracticeUiAction.Stop)
        harness.act(PracticeUiAction.Restart)
        harness.act(PracticeUiAction.SetManual(true))
        harness.begin(PracticeUiAction.Play(Move.of("f6f7")!!))
        refuses("moving both sides")
    }

    @Test
    fun theSettingTurnsPremovesOff() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        val practice = harness.settings.settings.value.practice
        harness.settings.setPractice(practice.copy(allowsPremoves = false))
        runCurrent()
        assertTrue(harness.queued.isEmpty() && harness.state.possiblePremoves.isEmpty())
        harness.queue("g3f3")
        harness.settle()
        assertEquals(listOf("f4", "Rg8+"), harness.sans)
    }

    @Test
    fun turningPremovesOffWhileAReplyIsShownHandsOverTheMove() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        pass(THINKING)
        harness.settings.setPractice(harness.settings.settings.value.practice.copy(allowsPremoves = false))
        runCurrent()
        assertTrue(harness.state.canMove)
        harness.settle()
        assertEquals(2, harness.sans.size)
    }

    @Test
    fun aPremoveCanStillChangeWhileTheReplyIsShown() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "f4f5")
        pass(THINKING)
        harness.queue("f4f5")
        harness.queue("g3h2")
        harness.begin(PracticeUiAction.RemovePremove(harness.state.premoves.last().id))
        assertEquals(listOf("f5"), harness.queued)
        harness.begin(PracticeUiAction.ClearPremoves)
        assertTrue(harness.state.canMove)
        assertTrue(harness.state.possiblePremoves.isEmpty())
    }

    @Test
    fun removingAPremoveRemovesWhatFollows() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3", "f3g4", "d1d5")
        harness.begin(PracticeUiAction.RemovePremove(harness.state.premoves[1].id))
        assertEquals(listOf("Kf3"), harness.queued)
        harness.begin(PracticeUiAction.RemovePremove(id = 99))
        assertEquals(listOf("Kf3"), harness.queued)
        harness.settle()
        assertEquals(listOf("f4", "Rg8+", "Kf3"), harness.sans.take(3))
    }

    // endregion

    // region Clearing

    @Test
    fun aHeldPremoveWaitsUntilItIsLetGo() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8", 3 to "g8f8")
        harness.playAndQueue("f2f4", "g3f3")
        harness.begin(PracticeUiAction.HoldPremoves(true))
        pass(5_000.milliseconds)
        assertEquals(listOf("f4", "Rg8+"), harness.sans)
        assertEquals(listOf("Kf3"), harness.queued)

        harness.begin(PracticeUiAction.HoldPremoves(false))
        assertEquals(listOf("f4", "Rg8+", "Kf3"), harness.sans)
    }

    @Test
    fun aHoldThatEndsInTimeChangesNothing() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        harness.begin(PracticeUiAction.HoldPremoves(true))
        pass(THINKING + 100.milliseconds)
        harness.begin(PracticeUiAction.HoldPremoves(false))
        assertEquals(2, harness.sans.size, "the reply is still being shown")
        pass(SHOWN)
        assertEquals("Kf3", harness.sans[2])
    }

    @Test
    fun clearingWhileHoldingPlaysNothing() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8", 3 to "g8f8")
        harness.playAndQueue("f2f4", "g3f3", "f3g4")
        harness.begin(PracticeUiAction.HoldPremoves(true))
        pass(THINKING + SHOWN)
        // The finger lifts: both happen before anything that waits can run.
        harness.store.onAction(PracticeUiAction.HoldPremoves(false))
        harness.act(PracticeUiAction.ClearPremoves)
        assertEquals(listOf("f4", "Rg8+"), harness.sans)
        assertTrue(harness.state.canMove && harness.queued.isEmpty())

        // The hold is over, so the next premove is free.
        harness.begin(PracticeUiAction.Play(Move.of("g3f3")!!))
        harness.queue("f3g4")
        harness.settle()
        assertEquals(listOf("f4", "Rg8+", "Kf3", "Rf8", "Kg4"), harness.sans)
    }

    @Test
    fun holdingNothingDoesNotHoldWhatComesLater() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.begin(PracticeUiAction.HoldPremoves(true))
        harness.playAndQueue("f2f4", "g3f3")
        harness.settle()
        assertEquals("Kf3", harness.sans[2])
    }

    @Test
    fun aPlayerWhoComesBackSeesTheReplyForItsWholeTime() = runTest {
        for (isReplyShownBefore in listOf(false, true)) {
            val harness = harness(ROOK_ENDING, 1 to "f8g8")
            harness.playAndQueue("f2f4", "g3f3")
            if (isReplyShownBefore) pass(THINKING + SHOWN - 1.milliseconds)
            harness.begin(PracticeUiAction.SetAway(true))
            pass(5_000.milliseconds)
            assertEquals(listOf("f4", "Rg8+"), harness.sans)
            assertEquals(PracticeActivity.REPLYING, harness.state.activity)

            harness.begin(PracticeUiAction.SetAway(false))
            pass(SHOWN - 1.milliseconds)
            assertEquals(2, harness.sans.size)
            pass(1.milliseconds)
            assertEquals("Kf3", harness.sans.last())
        }
    }

    @Test
    fun comingBackChangesNothingElse() = runTest {
        val thinking = harness(ROOK_ENDING, 1 to "f8g8")
        thinking.playAndQueue("f2f4", "g3f3")
        thinking.begin(PracticeUiAction.SetAway(true))
        thinking.begin(PracticeUiAction.SetAway(false))
        pass(THINKING + SHOWN)
        assertEquals("Kf3", thinking.sans.last())

        // The finger that rests on the button still decides.
        val held = harness(ROOK_ENDING, 1 to "f8g8")
        held.playAndQueue("f2f4", "g3f3")
        held.begin(PracticeUiAction.HoldPremoves(true))
        pass(THINKING)
        held.begin(PracticeUiAction.SetAway(true))
        held.begin(PracticeUiAction.SetAway(false))
        pass(5_000.milliseconds)
        assertEquals(2, held.sans.size)

        // Without premoves there is nothing to wait for.
        val idle = harness(ROOK_ENDING, 1 to "f8g8")
        idle.begin(PracticeUiAction.SetAway(true))
        idle.playAndQueue("f2f4")
        pass(THINKING)
        assertTrue(idle.state.canMove)
    }

    @Test
    fun aCoveredBoardKeepsPremovesBackUntilThePlayerSeesIt() = runTest {
        for (isReplyShownBefore in listOf(false, true)) {
            val harness = harness(ROOK_ENDING, 1 to "f8g8")
            harness.playAndQueue("f2f4", "g3f3")
            if (isReplyShownBefore) pass(THINKING + SHOWN - 1.milliseconds)
            harness.begin(PracticeUiAction.SetCovered(true))
            pass(5_000.milliseconds)
            // The opponent has replied, and the premove is still there.
            assertEquals(listOf("f4", "Rg8+"), harness.sans)
            assertEquals(listOf("Kf3"), harness.queued)

            harness.begin(PracticeUiAction.SetCovered(false))
            pass(SHOWN - 1.milliseconds)
            assertEquals(2, harness.sans.size)
            pass(1.milliseconds)
            assertEquals("Kf3", harness.sans.last())
            assertFalse(harness.state.isAssisted)
        }
    }

    @Test
    fun aPlayerWhoComesBackToACoveredBoardStillDoesNotSeeIt() = runTest {
        val leaving = listOf(PracticeUiAction.SetCovered(true), PracticeUiAction.SetAway(true))
        val returning = listOf(PracticeUiAction.SetAway(false), PracticeUiAction.SetCovered(false))
        // Whichever ends first, the other one still holds.
        for (order in listOf(returning, returning.reversed())) {
            val harness = harness(ROOK_ENDING, 1 to "f8g8")
            harness.playAndQueue("f2f4", "g3f3")
            leaving.forEach(harness::begin)
            pass(THINKING)
            harness.begin(order.first())
            pass(5_000.milliseconds)
            assertEquals(listOf("f4", "Rg8+"), harness.sans, "after ${order.first()}")

            harness.begin(order.last())
            pass(SHOWN)
            assertEquals("Kf3", harness.sans.last())
        }
    }

    @Test
    fun clearingWhileAwayFromAShownReplyGivesThePlayerTheMove() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        pass(THINKING)
        harness.begin(PracticeUiAction.SetAway(true))
        harness.begin(PracticeUiAction.ClearPremoves)
        harness.begin(PracticeUiAction.SetAway(false))
        harness.settle()
        assertTrue(harness.state.canMove)
        assertEquals(2, harness.sans.size)
    }

    @Test
    fun clearingWhileTheReplyIsShownGivesThePlayerTheMove() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        pass(THINKING)
        harness.begin(PracticeUiAction.ClearPremoves)
        assertEquals(PracticeActivity.IDLE, harness.state.activity)
        assertTrue(Move.of("g3f3")!! in harness.state.legalMoves)
        harness.settle()
        assertEquals(2, harness.sans.size)
    }

    @Test
    fun clearingLeavesTheOpponentThinking() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        harness.begin(PracticeUiAction.ClearPremoves)
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        harness.settle()
        assertEquals(listOf("f4", "Rg8+"), harness.sans)
    }

    @Test
    fun aLateTapOnClearAsksForNoHint() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8", 2 to "g3f3")
        harness.playAndQueue("f2f4", "g3f3")
        pass(THINKING)
        harness.begin(PracticeUiAction.ClearPremoves)
        assertTrue(harness.state.canMove && !harness.state.canRequestHint)
        harness.begin(PracticeUiAction.RequestHint)
        assertEquals(PracticeActivity.IDLE, harness.state.activity)
        pass(599.milliseconds)
        assertFalse(harness.state.canRequestHint)
        pass(1.milliseconds)
        assertTrue(harness.state.canRequestHint)
        harness.act(PracticeUiAction.RequestHint)
        assertEquals("Kf3", harness.state.hintSan)
    }

    @Test
    fun theHintAlsoRestsAfterTheLastPremoveWasPlayed() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8", 3 to "g8f8")
        harness.playAndQueue("f2f4", "g3f3")
        pass(THINKING + SHOWN + THINKING)
        assertEquals("Rf8", harness.sans.last())
        assertTrue(harness.state.canMove && !harness.state.canRequestHint)
        pass(150.milliseconds)
        assertTrue(harness.state.canRequestHint)
        assertFalse(harness.state.isAssisted)
    }

    @Test
    fun aHintWithoutPremovesNeedsNoRest() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        assertTrue(harness.state.canRequestHint)
        harness.begin(PracticeUiAction.Play(Move.of("f2f4")!!))
        assertFalse(harness.state.canRequestHint, "the opponent is thinking")
        pass(THINKING)
        assertTrue(harness.state.canRequestHint)
    }

    // endregion

    // region Interrupting

    @Test
    fun goingToAnotherMoveInterruptsTheOpponent() = runTest {
        for (isReplyShown in listOf(false, true)) {
            for (hasPremoves in listOf(false, true)) {
                val harness = harness(ROOK_ENDING, 1 to "f8g8")
                harness.playAndQueue("f2f4")
                if (hasPremoves) harness.queue("g3f3")
                if (isReplyShown) pass(THINKING)
                harness.act(PracticeUiAction.StepBack)
                assertTrue(harness.queued.isEmpty())
                // Before the reply it is the opponent's turn, and at the start the player's.
                assertEquals(isReplyShown, harness.state.canRequestReply)
                assertEquals(!isReplyShown, harness.state.canMove)
                assertEquals(if (isReplyShown) 0 else -1, harness.state.currentIndex)
                assertEquals(if (isReplyShown) 2 else 1, harness.sans.size, "nothing arrives later")
            }
        }
    }

    @Test
    fun choosingTheShownMoveDoesNotDisturbTheOpponent() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        harness.begin(PracticeUiAction.GoToMove(harness.state.line.single().id))
        harness.begin(PracticeUiAction.StepForward)
        harness.begin(PracticeUiAction.GoToEnd)
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        assertEquals(listOf("Kf3"), harness.queued)
        harness.settle()
        assertEquals(3, harness.sans.size)
    }

    @Test
    fun removingTheShownMoveInterruptsTheOpponent() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        harness.act(PracticeUiAction.RemoveMove(harness.state.line.single().id))
        assertTrue(harness.sans.isEmpty() && harness.queued.isEmpty() && harness.state.canMove)
    }

    @Test
    fun solvingInterruptsTheOpponent() = runTest {
        for (isReplyShown in listOf(false, true)) {
            val harness = harness(MATE_IN_TWO, 1 to "h8h7", 2 to "g1h1")
            harness.playAndQueue("f6f7", "g1g2")
            if (isReplyShown) pass(THINKING)
            harness.begin(PracticeUiAction.Solve)
            assertEquals(PracticeActivity.SOLVING, harness.state.activity)
            assertTrue(harness.queued.isEmpty())
            harness.settle()
            assertEquals(listOf("Kf7", "Kh7", "Qh1#"), harness.sans)
            assertEquals(true, harness.state.outcome?.isAssisted)
            assertTrue(harness.results.isEmpty())
        }
    }

    @Test
    fun solvingThatOnlyBroughtTheReplyIsNoHelp() = runTest {
        val harness = harness(MATE_IN_TWO, 1 to "h8h7", 2 to "g1h1")
        harness.playAndQueue("f6f7")
        harness.begin(PracticeUiAction.Solve)
        pass(THINKING)
        assertEquals(listOf("Kf7", "Kh7"), harness.sans)
        harness.act(PracticeUiAction.Stop)
        assertFalse(harness.state.isAssisted)
        harness.play("g1h1")
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 3)), harness.results)
    }

    @Test
    fun startingAgainAndMovingBothSidesClearPremoves() = runTest {
        for (action in listOf(PracticeUiAction.Restart, PracticeUiAction.SetManual(true))) {
            for (isReplyShown in listOf(false, true)) {
                val harness = harness(ROOK_ENDING, 1 to "f8g8")
                harness.playAndQueue("f2f4", "g3f3", "f3g4")
                if (isReplyShown) pass(THINKING)
                val moves = if (action == PracticeUiAction.Restart) 0 else harness.sans.size
                harness.act(action)
                assertTrue(harness.queued.isEmpty(), "$action")
                assertEquals(moves, harness.sans.size, "$action")
            }
        }
    }

    @Test
    fun leavingPlaysNothingMore() = runTest {
        val harness = harness(ROOK_ENDING, 1 to "f8g8")
        harness.playAndQueue("f2f4", "g3f3")
        pass(THINKING)
        harness.store.dispose()
        pass(5_000.milliseconds)
        assertEquals(2, harness.sans.size)
    }

    // endregion

    // region When something else happens

    @Test
    fun aMateByTheOpponentLeavesNothingToPremove() = runTest {
        val harness = harness("k7/8/8/8/8/1r6/r7/6K1 w - - 0 1", 1 to "b3b1", goal = Goal.DRAW)
        harness.playAndQueue("g1h1", "h1g1", "g1f1")
        harness.settle()
        assertEquals(GameEnd.CHECKMATE, harness.state.outcome?.end)
        assertEquals(listOf<Attempt>(Attempt.Failed), harness.results)
        assertEquals(listOf("Kh1", "Rb1#"), harness.sans)
        assertTrue(harness.queued.isEmpty())
        assertTrue(harness.notices.none { it is PracticeNotice.PremoveNotPossible })
    }

    @Test
    fun aFailedSearchClearsPremoves() = runTest {
        val harness = harness(ROOK_ENDING)
        harness.playAndQueue("f2f4", "g3f3")
        harness.settle()
        assertTrue(harness.queued.isEmpty())
        assertEquals(listOf<PracticeNotice>(PracticeNotice.EngineFailed), harness.notices)
        assertTrue(harness.state.canRequestReply)
    }

    @Test
    fun aDroppedConnectionOnlyDelaysThePremove() = runTest {
        val engine = FakePlatformEngine()
        // The tablebase fails, and the engine then takes its time.
        val harness = PracticeHarness(
            this, ROOK_ENDING, PlatformChessEngine(engine), pace = THINKING, settings = PracticeSettings(),
        )
        harness.playAndQueue("f2f4", "g3f3")
        pass(3_000.milliseconds)
        assertEquals(listOf("f4"), harness.sans)
        harness.queue("f3g4")
        engine.searches.single().completion.found("f8g8")
        runCurrent()
        assertTrue(PracticeNotice.TablebaseUnavailable in harness.notices)
        assertEquals(listOf("Kf3", "Kg4"), harness.queued)
        pass(SHOWN)
        assertEquals(listOf("f4", "Rg8+", "Kf3"), harness.sans)
        harness.store.dispose()
    }

    // endregion

    // region Trivial positions

    @Test
    fun keepPlayingGoesOnWithThePremoves() = runTest {
        val harness = harness(QUESTION, 1 to "h8h7", 3 to "h7h8", 5 to "h8h7")
        harness.playAndQueue("g3g5", "g5g2", "g2g7")
        pass(THINKING + SHOWN)
        assertEquals(listOf("Qg5", "Kh7", "Qxg2"), harness.sans)
        assertTrue(harness.state.isAskingToSolveTrivialPosition)
        assertEquals(1, harness.queued.size, "the rest waits for the answer")
        pass(5_000.milliseconds)
        assertEquals(3, harness.sans.size)

        harness.begin(PracticeUiAction.AnswerTrivialSolve(isAccepted = false))
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        pass(THINKING + SHOWN)
        assertEquals(listOf("Qg5", "Kh7", "Qxg2", "Kh8", "Qg7#"), harness.sans)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 5)), harness.results)
    }

    @Test
    fun finishingAnEasyWinClearsThePremoves() = runTest {
        val harness = harness(QUESTION, 1 to "h8h7", 3 to "h7h8", 4 to "g2g7")
        harness.playAndQueue("g3g5", "g5g2", "g2a2")
        pass(THINKING + SHOWN)
        harness.begin(PracticeUiAction.AnswerTrivialSolve(isAccepted = true))
        assertTrue(harness.queued.isEmpty())
        harness.settle()
        assertEquals(listOf("Qg5", "Kh7", "Qxg2", "Kh8", "Qg7#"), harness.sans)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 5)), harness.results)
    }

    @Test
    fun anAutomaticFinishTakesOverFromThePremoves() = runTest {
        val harness = harness(
            QUESTION, 1 to "h8h7", 3 to "h7h8", 4 to "g2g7",
            settings = PracticeSettings(useTablebase = false, trivialPositions = TrivialPositions.SOLVE),
        )
        harness.playAndQueue("g3g5", "g5g2", "g2a2")
        harness.settle()
        assertEquals(listOf("Qg5", "Kh7", "Qxg2", "Kh8", "Qg7#"), harness.sans)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 5)), harness.results)
    }

    @Test
    fun aQuestionAfterTheReplyComesBeforeThePremove() = runTest {
        // The question was not due after the player's move, because the setting said to play on.
        val harness = harness(
            QUESTION, 1 to "h8h7", 3 to "h7h8",
            settings = PracticeSettings(useTablebase = false, trivialPositions = TrivialPositions.PLAY_ON),
        )
        harness.play("g3g5")
        harness.playAndQueue("g5g2", "g2g7")
        harness.settings.setPractice(PracticeSettings(useTablebase = false))
        pass(THINKING + SHOWN)
        assertTrue(harness.state.isAskingToSolveTrivialPosition)
        assertEquals(4, harness.sans.size)

        harness.begin(PracticeUiAction.AnswerTrivialSolve(isAccepted = false))
        assertEquals(4, harness.sans.size)
        harness.settle()
        assertEquals("Qg7#", harness.sans.last())
    }

    @Test
    fun movingBothSidesWhileAskedClearsPremoves() = runTest {
        val harness = harness(QUESTION, 1 to "h8h7")
        harness.playAndQueue("g3g5", "g5g2", "g2a2")
        pass(THINKING + SHOWN)
        harness.act(PracticeUiAction.SetManual(true))
        harness.act(PracticeUiAction.AnswerTrivialSolve(isAccepted = false))
        assertTrue(harness.queued.isEmpty())
        assertTrue(harness.state.canMove)
    }

    // endregion

    private companion object {
        /** 1. Qg5 Kh7 2. Qxg2 leaves Black with a bare king, and Kh8 3. Qg7 is mate. */
        const val QUESTION = "7k/8/5K2/8/8/6Q1/6p1/8 w - - 0 1"
    }
}
