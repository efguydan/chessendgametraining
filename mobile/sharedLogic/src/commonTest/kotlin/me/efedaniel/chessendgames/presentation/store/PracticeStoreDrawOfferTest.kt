package me.efedaniel.chessendgames.presentation.store

import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceTimeBy
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.repository.Tablebase
import me.efedaniel.chessendgames.data.repository.TablebaseResult
import me.efedaniel.chessendgames.data.repository.TablebaseResult.Candidate
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.Board
import me.efedaniel.chessendgames.domain.model.Challenge
import me.efedaniel.chessendgames.domain.model.EndgamePosition
import me.efedaniel.chessendgames.domain.model.GameEnd
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.LessonPosition
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.presentation.state.DrawOffer
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.presentation.state.PracticeUiEvent
import me.efedaniel.chessendgames.testutil.FakeTablebase
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/** The pawns block each other, and each king walks around in its corner. */
private const val BLOCKED = "7k/8/8/4p3/4P3/8/8/K7 w - - 0 1"

/** With circles of four and five squares, no position comes up a third time before move 40. */
private val PLAYER_WALK = listOf("a1b1", "b1b2", "b2a2", "a2a1")
private val OPPONENT_WALK = listOf("h8g8", "g8f7", "f7g6", "g6h7", "h7h8")

/** How long the opponent takes where a test watches the time, and how long a reply is shown before a premove. */
private val THINKING = 450.milliseconds
private val SHOWN = 560.milliseconds

/** How long an offer cannot be accepted after it has come. */
private val REST = 600.milliseconds

class PracticeStoreDrawOfferTest {
    /** Says the same of every position, for the side to move, and leaves the choice of a move to the engine. */
    private class SteadyTablebase(var category: String = "draw") : Tablebase {
        override suspend fun lookup(fen: String): TablebaseResult {
            val afterMove = mapOf("draw" to "draw", "win" to "loss", "loss" to "win").getValue(category)
            return TablebaseResult(category, moves = Board(fen).legalMoves().map { Candidate(it.uci, afterMove) })
        }
    }

    private fun endgame(goal: Goal = Goal.DRAW) = EndgamePosition(BLOCKED, goal, mateIn = null)

    private fun lesson(goal: Goal = Goal.DRAW) = Challenge(LessonPosition("Title", "Hint", endgame(goal)))

    private fun TestScope.harness(
        challenge: Challenge = lesson(),
        tablebase: Tablebase = SteadyTablebase(),
        pace: Duration = Duration.ZERO,
        settings: PracticeSettings = PracticeSettings(),
    ): PracticeHarness {
        val replies = (0..<40).associate { it * 2 + 1 to OPPONENT_WALK[it % OPPONENT_WALK.size] }
        return PracticeHarness(
            this, challenge.fen, ScriptedEngine(replies.toMutableMap(), EngineScore.Centipawns(0)), pace = pace,
            tablebase = tablebase, settings = settings, challenge = challenge,
        )
    }

    private fun move(number: Int) = PLAYER_WALK[(number - 1) % PLAYER_WALK.size]

    /** Plays the moves with these numbers, counting from 1, and waits for the reply to each. */
    private fun PracticeHarness.hold(moves: IntRange) = moves.forEach { play(move(it)) }

    private fun PracticeHarness.answer(isAccepted: Boolean) = act(PracticeUiAction.AnswerDrawOffer(isAccepted))

    /** Lets time pass, and what is due at its end happen. */
    private fun TestScope.pass(time: Duration) {
        advanceTimeBy(time)
        runCurrent()
    }

    // region When it comes

    @Test
    fun theOfferComesAfterTheReplyToTheFifteenthMove() = runTest {
        val harness = harness(pace = THINKING)
        harness.hold(1..14)
        assertNull(harness.state.drawOffer)
        assertTrue(harness.state.canMove)

        harness.begin(PracticeUiAction.Play(Move.of(move(15))!!))
        assertNull(harness.state.drawOffer, "the opponent is still thinking")
        harness.settle()
        assertEquals(30, harness.sans.size)
        assertEquals(DrawOffer(moves = 15, canAccept = true), harness.state.drawOffer)
        assertTrue(harness.state.isAsking)
        assertFalse(harness.state.canMove || harness.state.canRequestHint)
        assertTrue(harness.state.legalMoves.isEmpty())
        assertNull(harness.state.outcome)
        assertTrue(harness.results.isEmpty())
    }

    @Test
    fun onlyADrawInALessonHasOffers() = runTest {
        val others = listOf(
            Challenge(endgame()),
            lesson(Goal.CHECKMATE),
            Challenge(puzzle = BLOCKED, mateIn = 3),
            Challenge(BLOCKED, Goal.DRAW, mateIn = null, moveLimit = null),
        )
        for (challenge in others) {
            val harness = harness(challenge)
            harness.hold(1..20)
            assertEquals(40, harness.sans.size)
            assertNull(harness.state.drawOffer, "$challenge")
        }
    }

    @Test
    fun theOpinionOfTheEngineIsNotEnough() = runTest {
        val switchedOff = harness(settings = PracticeSettings(useTablebase = false))
        val offline = harness(tablebase = FakeTablebase())
        val silent = harness(tablebase = FakeTablebase().apply { isSilent = true })
        for (harness in listOf(switchedOff, offline, silent)) {
            harness.hold(1..20)
            assertEquals(40, harness.sans.size)
            assertNull(harness.state.drawOffer)
        }

        // Once the tablebase answers, the offer is due.
        switchedOff.settings.setPractice(PracticeSettings())
        switchedOff.hold(21..21)
        assertEquals(DrawOffer(moves = 21, canAccept = true), switchedOff.state.drawOffer)
    }

    @Test
    fun aPositionThatIsNoDrawHasNoOffer() = runTest {
        for (category in listOf("win", "loss")) {
            val tablebase = SteadyTablebase()
            val harness = harness(tablebase = tablebase)
            harness.hold(1..14)
            tablebase.category = category
            harness.hold(15..18)
            assertEquals(36, harness.sans.size)
            assertNull(harness.state.drawOffer, category)

            tablebase.category = "draw"
            harness.hold(19..19)
            assertEquals(DrawOffer(moves = 19, canAccept = true), harness.state.drawOffer)
        }
    }

    @Test
    fun movesOfOtherLinesDoNotCount() = runTest {
        val harness = harness()
        harness.hold(1..14)
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.StepBack)
        harness.play("b1a1")
        assertEquals(28, harness.sans.size)
        assertNull(harness.state.drawOffer)
        harness.play("a1b1")
        assertEquals(DrawOffer(moves = 15, canAccept = true), harness.state.drawOffer)
    }

    @Test
    fun manualModeHasNoOffer() = runTest {
        val harness = harness()
        harness.act(PracticeUiAction.SetManual(true))
        for (number in 0..<20) harness.play(move(number + 1), OPPONENT_WALK[number % OPPONENT_WALK.size])
        assertEquals(40, harness.sans.size)
        assertNull(harness.state.drawOffer)

        val asked = harness()
        asked.hold(1..15)
        asked.act(PracticeUiAction.SetManual(true))
        assertNull(asked.state.drawOffer, "nobody is left to offer it")
        assertTrue(asked.state.canMove)
        asked.answer(isAccepted = true)
        assertNull(asked.state.end)
    }

    @Test
    fun solvingIsNotInterruptedAndDoesNotCount() = runTest {
        // The solver finds sixteen moves and then no more, while the opponent always has a reply.
        val solved = (0..<16).associate { it * 2 to move(it + 1) }
        val replies = (0..<40).associate { it * 2 + 1 to OPPONENT_WALK[it % OPPONENT_WALK.size] }
        val harness = PracticeHarness(
            this, BLOCKED, ScriptedEngine((solved + replies).toMutableMap(), EngineScore.Centipawns(0)),
            tablebase = SteadyTablebase(), settings = PracticeSettings(), challenge = lesson(),
        )
        harness.act(PracticeUiAction.Solve)
        assertEquals(32, harness.sans.size)
        assertNull(harness.state.drawOffer)
        harness.hold(17..30)
        assertNull(harness.state.drawOffer, "the player has made only fourteen moves")
        harness.hold(31..31)
        assertEquals(DrawOffer(moves = 31, canAccept = true), harness.state.drawOffer)

        // The moves of an earlier attempt do not count either.
        harness.act(PracticeUiAction.Restart)
        harness.act(PracticeUiAction.Solve)
        harness.hold(17..17)
        assertEquals(34, harness.sans.size)
        assertNull(harness.state.drawOffer)
    }

    @Test
    fun anEasyWinIsAskedAboutFirst() = runTest {
        // White takes the pawn, and Black has a bare king.
        val fen = "7k/8/8/8/8/8/6p1/K5Q1 w - - 0 1"
        val replies = (0..<20).associate { it * 2 + 1 to if (it % 2 == 0) "h8h7" else "h7h8" }
        val settings = PracticeSettings(countsRepetition = false, trivialPositions = TrivialPositions.PLAY_ON)
        val harness = PracticeHarness(
            this, fen, ScriptedEngine(replies.toMutableMap(), EngineScore.Centipawns(0)), pace = THINKING,
            tablebase = SteadyTablebase(), settings = settings,
            challenge = Challenge(LessonPosition("Title", "Hint", EndgamePosition(fen, Goal.DRAW, mateIn = null))),
        )
        harness.play("g1g2")
        harness.hold(1..13)
        harness.begin(PracticeUiAction.Play(Move.of(move(14))!!))
        harness.settings.setPractice(settings.copy(trivialPositions = TrivialPositions.ASK))
        harness.settle()
        assertEquals(30, harness.sans.size)
        assertTrue(harness.state.isAskingToSolveTrivialPosition)
        assertNull(harness.state.drawOffer)

        harness.act(PracticeUiAction.AnswerTrivialSolve(isAccepted = false))
        assertNull(harness.state.drawOffer, "it comes only after a reply")
        harness.hold(15..15)
        assertEquals(DrawOffer(moves = 16, canAccept = true), harness.state.drawOffer)
    }

    // endregion

    // region Answers

    @Test
    fun acceptingReachesTheGoalAndRecordsIt() = runTest {
        val harness = harness()
        harness.hold(1..15)
        harness.answer(isAccepted = true)
        val outcome = assertNotNull(harness.state.outcome)
        assertEquals(GameEnd.AGREEMENT, outcome.end)
        assertTrue(outcome.goalAchieved && outcome.isNewBest && !outcome.isAssisted)
        assertEquals(PracticeUiEvent.Finished(outcome), harness.events.last())
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 30)), harness.results)
        assertEquals(GameEnd.AGREEMENT, harness.state.end)
        assertFalse(harness.state.isAsking || harness.state.canMove)
        assertTrue(harness.store.pgn.endsWith("15. Ka2 Kh8 1/2-1/2"), harness.store.pgn)
    }

    /** Until the offer after the fifteenth move has just come. */
    private fun TestScope.justAsked(): PracticeHarness {
        val harness = harness(pace = THINKING)
        harness.hold(1..14)
        harness.begin(PracticeUiAction.Play(Move.of(move(15))!!))
        pass(THINKING)
        return harness
    }

    @Test
    fun aTapThatWasMeantForAnotherButtonDoesNotAccept() = runTest {
        val harness = justAsked()
        assertEquals(DrawOffer(moves = 15, canAccept = false), harness.state.drawOffer)
        harness.begin(PracticeUiAction.AnswerDrawOffer(isAccepted = true))
        pass(REST - 1.milliseconds)
        harness.begin(PracticeUiAction.AnswerDrawOffer(isAccepted = true))
        assertEquals(DrawOffer(moves = 15, canAccept = false), harness.state.drawOffer)
        assertNull(harness.state.end)
        pass(1.milliseconds)
        assertEquals(DrawOffer(moves = 15, canAccept = true), harness.state.drawOffer)

        // It does not rest again when the player has been away.
        harness.begin(PracticeUiAction.SetAway(true))
        harness.begin(PracticeUiAction.SetAway(false))
        harness.begin(PracticeUiAction.AnswerDrawOffer(isAccepted = true))
        assertEquals(GameEnd.AGREEMENT, harness.state.outcome?.end)
    }

    @Test
    fun playingOnNeedsNoRest() = runTest {
        val harness = justAsked()
        harness.begin(PracticeUiAction.AnswerDrawOffer(isAccepted = false))
        assertNull(harness.state.drawOffer)
        assertTrue(harness.state.canMove)
        pass(REST)
        assertNull(harness.state.drawOffer)
    }

    @Test
    fun everyOfferRestsForItsWholeTime() = runTest {
        val harness = justAsked()
        // Moving both sides withdraws the offer, and the next one comes while the first would still be resting.
        harness.begin(PracticeUiAction.SetManual(true))
        harness.begin(PracticeUiAction.SetManual(false))
        harness.begin(PracticeUiAction.Play(Move.of(move(16))!!))
        pass(THINKING)
        assertEquals(DrawOffer(moves = 16, canAccept = false), harness.state.drawOffer)
        pass(REST - 1.milliseconds)
        assertEquals(DrawOffer(moves = 16, canAccept = false), harness.state.drawOffer)
        pass(1.milliseconds)
        assertEquals(DrawOffer(moves = 16, canAccept = true), harness.state.drawOffer)
    }

    @Test
    fun theOfferIsToldOnceAndAfterTheReply() = runTest {
        val harness = justAsked()
        val (reply, asked) = harness.events.takeLast(2)
        assertEquals("Kh8", (reply as PracticeUiEvent.Moved).played.san)
        assertEquals(PracticeUiEvent.Asked, asked)
        pass(REST)
        harness.answer(isAccepted = false)
        harness.hold(16..29)
        assertEquals(1, harness.events.count { it == PracticeUiEvent.Asked })
        harness.hold(30..30)
        assertEquals(2, harness.events.count { it == PracticeUiEvent.Asked })
    }

    @Test
    fun playingOnBringsTheOfferBackAfterFifteenMoreMoves() = runTest {
        val harness = harness()
        harness.hold(1..15)
        harness.answer(isAccepted = false)
        assertNull(harness.state.drawOffer)
        assertTrue(harness.state.canMove)
        assertTrue(harness.store.pgn.endsWith("15. Ka2 Kh8 *"), harness.store.pgn)

        harness.hold(16..29)
        assertEquals(58, harness.sans.size)
        assertNull(harness.state.drawOffer)
        harness.hold(30..30)
        assertEquals(DrawOffer(moves = 30, canAccept = true), harness.state.drawOffer)
        harness.answer(isAccepted = true)
        assertEquals(listOf<Attempt>(Attempt.Solved(halfMoves = 60)), harness.results)
    }

    @Test
    fun steppingBackDoesNotBringADeclinedOfferForward() = runTest {
        val harness = harness()
        harness.hold(1..15)
        harness.answer(isAccepted = false)
        repeat(4) { harness.act(PracticeUiAction.StepBack) }
        harness.hold(14..27)
        assertNull(harness.state.drawOffer, "these are only fourteen moves")
        harness.hold(28..28)
        assertEquals(DrawOffer(moves = 28, canAccept = true), harness.state.drawOffer)
    }

    @Test
    fun withHelpTheDrawIsNotRecorded() = runTest {
        val harness = harness()
        harness.hold(1..14)
        // Moving for the opponent is help as well.
        harness.act(PracticeUiAction.StepBack)
        harness.play(OPPONENT_WALK[13 % OPPONENT_WALK.size])
        assertTrue(harness.state.isAssisted)
        harness.hold(15..15)
        harness.answer(isAccepted = true)
        assertEquals(true, harness.state.outcome?.goalAchieved)
        assertEquals(true, harness.state.outcome?.isAssisted)
        assertTrue(harness.results.isEmpty())
    }

    @Test
    fun nothingElseWorksUntilTheAnswer() = runTest {
        val harness = harness()
        harness.answer(isAccepted = true)
        assertNull(harness.state.end, "there was no offer")
        harness.hold(1..15)
        val asked = harness.state
        val ignored = listOf(
            PracticeUiAction.StepBack, PracticeUiAction.GoToStart, PracticeUiAction.RequestHint,
            PracticeUiAction.Solve, PracticeUiAction.RequestReply, PracticeUiAction.Stop,
            PracticeUiAction.Play(Move.of(move(16))!!), PracticeUiAction.AnswerTrivialSolve(isAccepted = true),
        )
        for (action in ignored) {
            harness.act(action)
            assertEquals(asked, harness.state, "$action")
        }
    }

    // endregion

    // region Afterwards

    @Test
    fun restartingStartsTheCountAgain() = runTest {
        val harness = harness()
        harness.hold(1..15)
        harness.act(PracticeUiAction.Restart)
        assertNull(harness.state.drawOffer)
        harness.hold(1..14)
        assertNull(harness.state.drawOffer)
        harness.hold(15..15)
        assertNotNull(harness.state.drawOffer)

        // Having declined does not matter in the next attempt.
        harness.answer(isAccepted = false)
        harness.act(PracticeUiAction.Restart)
        harness.hold(1..15)
        assertNotNull(harness.state.drawOffer)
        harness.answer(isAccepted = true)
        harness.act(PracticeUiAction.Restart)
        assertNull(harness.state.end)
        assertTrue(harness.state.canMove)
    }

    @Test
    fun steppingBackAfterAcceptingGoesOn() = runTest {
        val harness = harness()
        harness.hold(1..15)
        harness.answer(isAccepted = true)
        harness.act(PracticeUiAction.StepBack)
        assertNull(harness.state.outcome)
        assertNull(harness.state.end)
        assertTrue(harness.state.canMove && harness.state.canRequestReply)
        assertTrue(harness.store.pgn.endsWith("15. Ka2 *"), harness.store.pgn)

        // As with every other end, the last position stays over for who only looks through the moves.
        harness.act(PracticeUiAction.GoToEnd)
        assertEquals(GameEnd.AGREEMENT, harness.state.end)
        assertNull(harness.state.outcome)
        assertTrue(harness.store.pgn.endsWith("1/2-1/2"))

        // Whoever plays on gets the offer again, and can decline it now.
        harness.act(PracticeUiAction.StepBack)
        harness.act(PracticeUiAction.RequestReply)
        assertNull(harness.state.end)
        assertEquals(DrawOffer(moves = 15, canAccept = true), harness.state.drawOffer)
        harness.answer(isAccepted = false)
        harness.hold(16..16)
        assertEquals(32, harness.sans.size)
        assertEquals(1, harness.results.size)
    }

    // endregion

    // region Premoves

    /** Up to the offer, with two moves waiting behind it. */
    private fun TestScope.askedWithPremoves(): PracticeHarness {
        val harness = harness(pace = THINKING)
        harness.hold(1..14)
        harness.begin(PracticeUiAction.Play(Move.of(move(15))!!))
        harness.begin(PracticeUiAction.Premove(Move.of(move(16))!!))
        harness.begin(PracticeUiAction.Premove(Move.of(move(17))!!))
        return harness
    }

    private val PracticeHarness.queued get() = state.premoves.map { it.move.uci }

    @Test
    fun premovesWaitBehindTheOffer() = runTest {
        val harness = askedWithPremoves()
        pass(THINKING)
        assertNotNull(harness.state.drawOffer)
        assertEquals(PracticeActivity.IDLE, harness.state.activity)
        pass(5_000.milliseconds)
        assertEquals(30, harness.sans.size)
        assertEquals(listOf(move(16), move(17)), harness.queued)

        harness.begin(PracticeUiAction.AnswerDrawOffer(isAccepted = false))
        assertEquals(PracticeActivity.REPLYING, harness.state.activity)
        pass(SHOWN)
        assertEquals(31, harness.sans.size)
        assertEquals(listOf(move(17)), harness.queued)
        harness.settle()
        assertEquals(34, harness.sans.size)
        assertNull(harness.state.drawOffer)
    }

    @Test
    fun acceptingClearsThePremoves() = runTest {
        val harness = askedWithPremoves()
        pass(THINKING + REST)
        harness.answer(isAccepted = true)
        assertTrue(harness.queued.isEmpty())
        assertEquals(30, harness.sans.size)
        assertEquals(GameEnd.AGREEMENT, harness.state.outcome?.end)
    }

    @Test
    fun theOfferWaitsWhileThePlayerIsAway() = runTest {
        val harness = askedWithPremoves()
        harness.begin(PracticeUiAction.SetAway(true))
        pass(5_000.milliseconds)
        assertNotNull(harness.state.drawOffer)
        harness.begin(PracticeUiAction.SetAway(false))
        pass(5_000.milliseconds)
        assertEquals(30, harness.sans.size)
        assertNotNull(harness.state.drawOffer)

        harness.begin(PracticeUiAction.AnswerDrawOffer(isAccepted = false))
        pass(SHOWN)
        assertEquals(31, harness.sans.size)
    }

    // endregion
}
