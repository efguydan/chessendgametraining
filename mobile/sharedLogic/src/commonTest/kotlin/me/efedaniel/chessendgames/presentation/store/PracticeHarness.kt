package me.efedaniel.chessendgames.presentation.store

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import me.efedaniel.chessendgames.data.repository.ResultRecorder
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.Challenge
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.Side
import me.efedaniel.chessendgames.domain.usecase.ChessEngine
import me.efedaniel.chessendgames.domain.usecase.EngineException
import me.efedaniel.chessendgames.domain.usecase.EngineReply
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.domain.usecase.MoveAdvisor
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.presentation.state.PracticeUiEvent
import me.efedaniel.chessendgames.testutil.FakeSettingsRepository
import me.efedaniel.chessendgames.testutil.FakeTablebase
import kotlin.test.assertEquals
import kotlin.time.Duration

/** 1. Kf7 Kh7 2. Qh1# */
internal const val MATE_IN_TWO = "7k/8/5K2/8/8/8/8/6Q1 w - - 0 1"

/** 1. Qxg2 leaves Black with a bare king. */
internal const val ALMOST_TRIVIAL = "7k/8/5K2/8/8/8/6p1/6Q1 w - - 0 1"

/** Answers with a prepared move for each number of half-moves already played. */
internal class ScriptedEngine(
    val replies: MutableMap<Int, String>,
    var score: EngineScore = EngineScore.Mate(-1),
) : ChessEngine {
    /** What the searches so far were given. */
    val limits = mutableListOf<SearchLimit>()

    override suspend fun bestMove(fen: String, moves: List<Move>, limit: SearchLimit): EngineReply {
        limits += limit
        val reply = replies[moves.size]?.let(Move::of) ?: throw EngineException("not in the script")
        return EngineReply(reply, score)
    }
}

internal class PracticeHarness(
    private val testScope: TestScope,
    fen: String,
    engine: ChessEngine,
    goal: Goal = Goal.CHECKMATE,
    moveLimit: Int? = null,
    player: Side? = null,
    pace: Duration = Duration.ZERO,
    tablebase: FakeTablebase = FakeTablebase(),
    settings: PracticeSettings = PracticeSettings(useTablebase = false),
    firstMove: String? = null,
) {
    val settings = FakeSettingsRepository(settings)
    val results = mutableListOf<Attempt>()
    val events = mutableListOf<PracticeUiEvent>()
    val notices get() = events.filterIsInstance<PracticeUiEvent.Noticed>().map { it.notice }

    val store = PracticeStore(
        challenge = Challenge(fen, goal, mateIn = null, moveLimit = moveLimit, firstMove = firstMove?.let(Move::of)),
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

    /** Performs the action, and leaves what the app does next for later. */
    fun begin(action: PracticeUiAction) {
        store.onAction(action)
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
