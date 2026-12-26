package me.efedaniel.chessendgames.presentation.store

import dev.zacsweers.metro.Inject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.receiveAsFlow
import kotlinx.coroutines.launch
import me.efedaniel.chessendgames.data.repository.ResultRecorder
import me.efedaniel.chessendgames.data.repository.SettingsRepository
import me.efedaniel.chessendgames.di.AppDispatchers
import me.efedaniel.chessendgames.domain.model.Attempt
import me.efedaniel.chessendgames.domain.model.Board
import me.efedaniel.chessendgames.domain.model.Challenge
import me.efedaniel.chessendgames.domain.model.FenException
import me.efedaniel.chessendgames.domain.model.GameEnd
import me.efedaniel.chessendgames.domain.model.Goal
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.model.MoveTree
import me.efedaniel.chessendgames.domain.model.PracticeSettings
import me.efedaniel.chessendgames.domain.model.Side
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import me.efedaniel.chessendgames.domain.usecase.Advice
import me.efedaniel.chessendgames.domain.usecase.MoveAdvisor
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import me.efedaniel.chessendgames.presentation.state.LineMove
import me.efedaniel.chessendgames.presentation.state.PracticeActivity
import me.efedaniel.chessendgames.presentation.state.PracticeNotice
import me.efedaniel.chessendgames.presentation.state.PracticeOutcome
import me.efedaniel.chessendgames.presentation.state.PracticeUiAction
import me.efedaniel.chessendgames.presentation.state.PracticeUiEvent
import me.efedaniel.chessendgames.presentation.state.PracticeUiState
import me.efedaniel.chessendgames.presentation.state.TriedMove
import kotlin.native.ObjCName
import kotlin.time.Duration
import kotlin.time.Duration.Companion.milliseconds

/**
 * Plays one challenge: the player against the best defence, with hints, solving and free exploration.
 *
 * Make one per visit with [PracticeStoreFactory] and call [dispose] when leaving. Use it from the main thread
 * only: an action has taken effect in [state] by the time [onAction] returns.
 */
public class PracticeStore internal constructor(
    public val challenge: Challenge,
    player: Side?,
    private val settings: SettingsRepository,
    private val advisor: MoveAdvisor,
    /** `null` when the result does not belong in the player's progress. */
    private val recorder: ResultRecorder?,
    /** Must not run a new coroutine before the current code returns, so not `Dispatchers.Main.immediate`. */
    private val scope: CoroutineScope,
    /** Shortest time a move takes to appear, so replies can be followed by eye. */
    private val pace: Duration = 450.milliseconds,
) {
    private var tree = MoveTree(Board(challenge.fen))

    /** The side the player has. */
    public val player: Side = player ?: tree.start.sideToMove

    private var activity = PracticeActivity.IDLE
    private var hint: Move? = null
    private var outcome: PracticeOutcome? = null
    private var isAssisted = false
    private var isManual = false
    private var isAskingToSolveTrivialPosition = false

    private var thinking: Job? = null
    private val startsTrivial = tree.start.isTrivialWin(this.player)
    private var hasOfferedTrivialSolve = startsTrivial
    private var isSolvingTrivialPosition = false

    /** The player stopped the app from finishing a trivial position, so it must not start again by itself. */
    private var hasStoppedTrivialSolve = false
    private var isTablebaseReachable = true

    private val practiceSettings: PracticeSettings get() = settings.settings.value.practice
    private val end: GameEnd? get() = tree.game.end(practiceSettings.countsRepetition)
    private val canMove: Boolean
        get() = activity == PracticeActivity.IDLE && !isAskingToSolveTrivialPosition && end == null
    private val canRequestReply: Boolean get() = canMove && !isManual && tree.board.sideToMove != player

    private val _state = MutableStateFlow(snapshot())
    public val state: StateFlow<PracticeUiState> = _state.asStateFlow()

    private val pendingEvents = ArrayDeque<PracticeUiEvent>()
    private val _events = Channel<PracticeUiEvent>(Channel.UNLIMITED)

    /** Events wait here until they are collected, each for one collector. */
    public val events: Flow<PracticeUiEvent> = _events.receiveAsFlow()

    /** The moves up to the shown position, for sharing. */
    public val pgn: String get() = tree.game.pgn

    init {
        // Whether repetition counts decides if the position is over.
        scope.launch { settings.settings.collect { publish() } }
    }

    public fun onAction(@ObjCName(swiftName = "_") action: PracticeUiAction) {
        when (action) {
            PracticeUiAction.Begin -> begin()
            is PracticeUiAction.Play -> play(action.move)
            PracticeUiAction.RequestReply -> replyIfNeeded()
            PracticeUiAction.RequestHint -> if (canMove) think(PracticeActivity.FINDING_HINT)
            PracticeUiAction.Solve -> if (canMove) think(PracticeActivity.SOLVING)
            PracticeUiAction.Stop -> stop()
            is PracticeUiAction.SetManual -> setManual(action.isManual)
            is PracticeUiAction.AnswerTrivialSolve -> answerTrivialSolve(action.isAccepted)
            PracticeUiAction.Restart -> restart()
            PracticeUiAction.StepBack -> navigate { stepBack() }
            PracticeUiAction.StepForward -> navigate { stepForward() }
            PracticeUiAction.GoToStart -> navigate { goTo(null) }
            PracticeUiAction.GoToEnd -> navigate { goToEnd() }
            is PracticeUiAction.GoToMove -> navigate { goTo(action.id) }
            is PracticeUiAction.RemoveMove -> navigate { remove(action.id) }
        }
        publish()
    }

    /** Stops the engine. The store does nothing useful after this. */
    public fun dispose() {
        scope.cancel()
    }

    // region Playing

    private fun begin() {
        if (tree.isEmpty) replyIfNeeded()
    }

    private fun play(move: Move) {
        if (!canMove || !tree.board.isLegal(move)) return
        if (tree.board.sideToMove != player) isAssisted = true
        hint = null
        outcome = null
        val played = tree.play(move) ?: return
        pendingEvents += PracticeUiEvent.Moved(played)
        if (finishIfOver() || offerTrivialSolve()) return
        replyIfNeeded()
    }

    private fun stop() {
        when (activity) {
            PracticeActivity.SOLVING -> {
                if (isSolvingTrivialPosition) hasStoppedTrivialSolve = true
                stopThinking()
                replyIfNeeded()
            }
            // Looking for a hint does not change whose turn it is, so no reply is due that was not before.
            PracticeActivity.FINDING_HINT -> stopThinking()
            PracticeActivity.IDLE, PracticeActivity.REPLYING -> Unit
        }
    }

    private fun setManual(manual: Boolean) {
        isManual = manual
        if (manual && activity == PracticeActivity.REPLYING) stopThinking()
        if (!manual) replyIfNeeded()
    }

    private fun answerTrivialSolve(isAccepted: Boolean) {
        if (!isAskingToSolveTrivialPosition) return
        isAskingToSolveTrivialPosition = false
        if (isAccepted) solveTrivialPosition() else replyIfNeeded()
    }

    private fun restart() {
        stopThinking()
        tree = MoveTree(tree.start)
        outcome = null
        hint = null
        isAssisted = false
        isManual = false
        isAskingToSolveTrivialPosition = false
        hasOfferedTrivialSolve = startsTrivial
        hasStoppedTrivialSolve = false
        // The connection may be back.
        isTablebaseReachable = true
        begin()
    }

    private fun navigate(change: MoveTree.() -> Unit) {
        if (activity != PracticeActivity.IDLE || isAskingToSolveTrivialPosition) return
        hint = null
        outcome = null
        tree.change()
        if (tree.current == null) replyIfNeeded()
    }

    // endregion

    // region Thinking

    private fun replyIfNeeded() {
        if (canRequestReply) think(PracticeActivity.REPLYING)
    }

    private fun solveTrivialPosition() {
        isSolvingTrivialPosition = true
        think(PracticeActivity.SOLVING)
    }

    private fun stopThinking() {
        thinking?.cancel()
        thinking = null
        activity = PracticeActivity.IDLE
        isSolvingTrivialPosition = false
    }

    private fun think(activity: PracticeActivity) {
        thinking?.cancel()
        hint = null
        outcome = null
        this.activity = activity
        thinking = scope.launch {
            do {
                val advice = try {
                    advise()
                } catch (_: Exception) {
                    null
                }
                // Stopped while waiting, so whatever came back is no longer wanted.
                ensureActive()
                val continues = if (advice != null) follow(advice) else giveUp()
                publish()
            } while (continues)
        }
    }

    private suspend fun advise(): Advice = coroutineScope {
        val minimumTime = launch { if (activity != PracticeActivity.FINDING_HINT) delay(pace) }
        advisor.advise(
            tree.game,
            useTablebase = practiceSettings.useTablebase && isTablebaseReachable && !isSolvingTrivialPosition,
            limit = if (isSolvingTrivialPosition) SearchLimit.trivialPosition else practiceSettings.limit,
        ).also { minimumTime.join() }
    }

    /** Returns `true` when the app should carry on with the next move. */
    private fun follow(advice: Advice): Boolean {
        if (advice.tablebaseFailed) {
            isTablebaseReachable = false
            notice(PracticeNotice.TablebaseUnavailable)
        }
        if (activity == PracticeActivity.FINDING_HINT) {
            activity = PracticeActivity.IDLE
            isAssisted = true
            hint = advice.move
            return false
        }
        val played = tree.play(advice.move) ?: return giveUp()
        if (activity == PracticeActivity.SOLVING && !isSolvingTrivialPosition) isAssisted = true
        pendingEvents += PracticeUiEvent.Moved(played)
        if (finishIfOver()) return false
        if (activity == PracticeActivity.SOLVING) return true

        activity = PracticeActivity.IDLE
        if (!offerTrivialSolve()) announce(advice)
        return false
    }

    /** Hands the position back to the player. Returns `false`, as there is nothing to carry on with. */
    private fun giveUp(): Boolean {
        stopThinking()
        notice(PracticeNotice.EngineFailed)
        return false
    }

    /** Tells the player where they stand after the opponent's reply. */
    private fun announce(advice: Advice) {
        val mateIn = advice.mateIn
        if (mateIn != null) {
            notice(if (mateIn < 0) PracticeNotice.MateAvailable(-mateIn) else PracticeNotice.FacingMate(mateIn))
        } else if (challenge.goal == Goal.CHECKMATE &&
            (advice.outlook == Advice.Outlook.DRAWN || advice.outlook == Advice.Outlook.WINNING)
        ) {
            notice(PracticeNotice.WinNoLongerForced)
        }
    }

    /** Returns `true` when it took over, either by asking or by starting to solve. */
    private fun offerTrivialSolve(): Boolean {
        if (startsTrivial || hasStoppedTrivialSolve || isManual || !tree.board.isTrivialWin(player)) return false
        when (practiceSettings.trivialPositions) {
            TrivialPositions.SOLVE -> solveTrivialPosition()
            TrivialPositions.ASK -> {
                if (hasOfferedTrivialSolve) return false
                hasOfferedTrivialSolve = true
                isAskingToSolveTrivialPosition = true
            }
            TrivialPositions.PLAY_ON -> return false
        }
        return true
    }

    private fun finishIfOver(): Boolean {
        val end = end ?: return false
        stopThinking()

        val game = tree.game
        val playerMated = end == GameEnd.CHECKMATE && game.board.sideToMove != player
        val halfMoves = game.history.size
        val isWithinLimit = challenge.moveLimit == null || (halfMoves + 1) / 2 <= challenge.moveLimit
        val goalAchieved =
            isWithinLimit && (playerMated || (challenge.goal == Goal.DRAW && end != GameEnd.CHECKMATE))

        val attempt = if (goalAchieved) Attempt.Solved(halfMoves) else Attempt.Failed
        val isNewBest = !isAssisted && recorder?.record(attempt, challenge.fen) == true
        val outcome = PracticeOutcome(end, goalAchieved, isAssisted, isNewBest, halfMoves)
        this.outcome = outcome
        pendingEvents += PracticeUiEvent.Finished(outcome)
        return true
    }

    // endregion

    // region Publishing

    private fun notice(notice: PracticeNotice) {
        pendingEvents += PracticeUiEvent.Noticed(notice)
    }

    /** Shows the new state first, so whoever receives an event already finds its result there. */
    private fun publish() {
        _state.value = snapshot()
        while (true) _events.trySend(pendingEvents.removeFirstOrNull() ?: break)
    }

    private fun snapshot(): PracticeUiState {
        val board = tree.board
        val canMove = canMove
        val line = tree.line
        return PracticeUiState(
            board = board,
            legalMoves = if (canMove) board.legalMoves() else emptyList(),
            activity = activity,
            hint = hint,
            outcome = outcome,
            end = end,
            line = line.map { node ->
                LineMove(node.id, node.played, tree.alternativesTo(node.id).map { TriedMove(it.id, it.played) })
            },
            currentIndex = line.indexOfFirst { it.id == tree.current },
            isAssisted = isAssisted,
            isManual = isManual,
            isAskingToSolveTrivialPosition = isAskingToSolveTrivialPosition,
            canMove = canMove,
            canRequestReply = canRequestReply,
            canStepBack = tree.canStepBack,
            canStepForward = tree.canStepForward,
        )
    }

    // endregion
}

private val PracticeSettings.limit: SearchLimit get() = SearchLimit(searchDepth, searchSeconds * 1000)

@Inject
public class PracticeStoreFactory internal constructor(
    private val settings: SettingsRepository,
    private val advisor: MoveAdvisor,
    private val recorder: ResultRecorder,
    private val dispatchers: AppDispatchers,
) {
    /**
     * @param player The side the player has, or `null` for the side to move.
     * @param recordsResult Whether the result belongs in the player's progress, as it does for positions from the
     * catalogue but not for mate puzzles.
     */
    @Throws(FenException::class)
    public fun create(challenge: Challenge, player: Side?, recordsResult: Boolean): PracticeStore = PracticeStore(
        challenge = challenge,
        player = player,
        settings = settings,
        advisor = advisor,
        recorder = recorder.takeIf { recordsResult },
        scope = CoroutineScope(SupervisorJob() + dispatchers.main),
    )
}
