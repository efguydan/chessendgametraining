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
import kotlinx.coroutines.flow.first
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
import me.efedaniel.chessendgames.domain.model.Premove
import me.efedaniel.chessendgames.domain.model.PremovePlan
import me.efedaniel.chessendgames.domain.model.Side
import me.efedaniel.chessendgames.domain.model.TrivialPositions
import me.efedaniel.chessendgames.domain.usecase.Advice
import me.efedaniel.chessendgames.domain.usecase.MoveAdvisor
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import me.efedaniel.chessendgames.presentation.state.DrawOffer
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
    private var drawOffer: DrawOffer? = null
    private var offerRest: Job? = null

    /** What the player has played in this attempt, in any line, since they last declined a draw. */
    private var movesSinceDeclining = 0

    private var thinking: Job? = null
    private val startsTrivial = tree.start.isTrivialWin(this.player)
    private var hasOfferedTrivialSolve = startsTrivial
    private var isSolvingTrivialPosition = false

    /** The player stopped the app from finishing a trivial position, so it must not start again by itself. */
    private var hasStoppedTrivialSolve = false
    private var isTablebaseReachable = true

    /** Only while the opponent is replying, or behind a question. */
    private var premoves = emptyList<Premove>()
    private var nextPremoveId = 0
    private val arePremovesHeld = MutableStateFlow(false)
    private var isAway = false
    private var hintRest: Job? = null
    private var isHintResting = false

    private val practiceSettings: PracticeSettings get() = settings.settings.value.practice
    private val end: GameEnd? get() = tree.game.end(practiceSettings.countsRepetition)
    private val isAsking: Boolean get() = isAskingToSolveTrivialPosition || drawOffer != null
    private val canMove: Boolean get() = activity == PracticeActivity.IDLE && !isAsking && end == null
    private val canRequestReply: Boolean get() = canMove && !isManual && tree.board.sideToMove != player
    private val canPremove: Boolean get() = activity == PracticeActivity.REPLYING && practiceSettings.allowsPremoves

    /** The opponent has replied, and the first premove is about to answer. */
    private val isShowingReply: Boolean
        get() = activity == PracticeActivity.REPLYING && tree.board.sideToMove == player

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
        scope.launch {
            settings.settings.collect {
                if (!it.practice.allowsPremoves) keepPremoves(0)
                publish()
            }
        }
    }

    public fun onAction(@ObjCName(swiftName = "_") action: PracticeUiAction) {
        when (action) {
            PracticeUiAction.Begin -> begin()
            is PracticeUiAction.Play -> play(action.move)
            PracticeUiAction.RequestReply -> replyIfNeeded()
            PracticeUiAction.RequestHint -> if (canMove && !isHintResting) think(PracticeActivity.FINDING_HINT)
            PracticeUiAction.Solve ->
                if (canMove || activity == PracticeActivity.REPLYING) think(PracticeActivity.SOLVING)
            PracticeUiAction.Stop -> stop()
            is PracticeUiAction.SetManual -> setManual(action.isManual)
            is PracticeUiAction.AnswerTrivialSolve -> answerTrivialSolve(action.isAccepted)
            is PracticeUiAction.AnswerDrawOffer -> answerDrawOffer(action.isAccepted)
            PracticeUiAction.Restart -> restart()
            PracticeUiAction.StepBack -> navigate { stepBack() }
            PracticeUiAction.StepForward -> navigate { stepForward() }
            PracticeUiAction.GoToStart -> navigate { goTo(null) }
            PracticeUiAction.GoToEnd -> navigate { goToEnd() }
            is PracticeUiAction.GoToMove -> navigate { goTo(action.id) }
            is PracticeUiAction.RemoveMove -> navigate { remove(action.id) }
            is PracticeUiAction.Premove -> premove(action.move)
            is PracticeUiAction.RemovePremove -> keepPremoves(premoves.indexOfFirst { it.id == action.id })
            PracticeUiAction.ClearPremoves -> keepPremoves(0)
            is PracticeUiAction.HoldPremoves -> arePremovesHeld.value = action.isHeld && premoves.isNotEmpty()
            is PracticeUiAction.SetAway -> setAway(action.isAway)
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

    private fun play(move: Move, isPremove: Boolean = false) {
        if (!canMove || !tree.board.isLegal(move)) return
        if (tree.board.sideToMove != player) isAssisted = true
        hint = null
        outcome = null
        val played = tree.play(move) ?: return
        if (played.side == player) movesSinceDeclining += 1
        pendingEvents += PracticeUiEvent.Moved(played, isPremove)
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
        if (manual) {
            if (activity == PracticeActivity.REPLYING) stopThinking()
            // There is no opponent any more.
            drawOffer = null
            keepPremoves(0)
        }
        if (!manual) replyIfNeeded()
    }

    private fun answerTrivialSolve(isAccepted: Boolean) {
        if (!isAskingToSolveTrivialPosition) return
        isAskingToSolveTrivialPosition = false
        if (isAccepted) solveTrivialPosition() else if (!answerWithPremove()) replyIfNeeded()
    }

    private fun answerDrawOffer(isAccepted: Boolean) {
        val offer = drawOffer ?: return
        if (isAccepted && !offer.canAccept) return
        drawOffer = null
        if (isAccepted) {
            tree.agreeToDraw()
            finishIfOver()
        } else {
            movesSinceDeclining = 0
            answerWithPremove()
        }
    }

    private fun restart() {
        stopThinking()
        tree = MoveTree(tree.start)
        outcome = null
        hint = null
        isAssisted = false
        isManual = false
        isAskingToSolveTrivialPosition = false
        drawOffer = null
        movesSinceDeclining = 0
        hasOfferedTrivialSolve = startsTrivial
        hasStoppedTrivialSolve = false
        // The connection may be back.
        isTablebaseReachable = true
        begin()
    }

    private fun navigate(change: MoveTree.() -> Unit) {
        val isReplying = activity == PracticeActivity.REPLYING
        if ((activity != PracticeActivity.IDLE && !isReplying) || isAsking) return
        val before = tree.current
        tree.change()
        // Only going somewhere else interrupts the opponent.
        if (isReplying && tree.current == before) return
        stopThinking()
        hint = null
        outcome = null
        if (tree.current == null) replyIfNeeded()
    }

    // endregion

    // region Premoves

    private fun premove(move: Move) {
        if (!canPremove) return
        premoves = PremovePlan(tree.board, player, premoves).adding(move, nextPremoveId) ?: return
        nextPremoveId += 1
    }

    /** Drops every premove after the first [count]. */
    private fun keepPremoves(count: Int) {
        if (count !in premoves.indices) return
        premoves = premoves.take(count)
        if (premoves.isNotEmpty()) return
        arePremovesHeld.value = false
        restHint()
        // The opponent has replied already, so the player can move now.
        if (isShowingReply) stopThinking()
    }

    /** Hint takes the place of the button that clears the premoves, and must not get a tap that was meant for that. */
    private fun restHint() {
        hintRest?.cancel()
        isHintResting = true
        hintRest = scope.launch {
            delay(BUTTON_REST)
            isHintResting = false
            publish()
        }
    }

    private fun setAway(isAway: Boolean) {
        this.isAway = isAway
        if (!isShowingReply) return
        // The time to see the reply starts when the player is back, however much of it had passed.
        thinking?.cancel()
        answerWithPremove()
    }

    /**
     * Shows the reply for a moment and then plays the first premove, once the player is there to see it. Returns
     * `false` when there is none to play.
     */
    private fun answerWithPremove(): Boolean {
        if (premoves.isEmpty() || tree.board.sideToMove != player) return false
        activity = PracticeActivity.REPLYING
        if (isAway) return true
        thinking = scope.launch {
            delay(REPLY_SHOWN)
            arePremovesHeld.first { !it }
            playPremove()
            publish()
        }
        return true
    }

    /** Plays the first premove exactly as if the player had made the move now. */
    private fun playPremove() {
        val next = premoves.first()
        val count = premoves.size
        if (!tree.board.isLegal(next.move)) {
            keepPremoves(0)
            notice(PracticeNotice.PremoveNotPossible(next, count))
            return
        }
        activity = PracticeActivity.IDLE
        if (count == 1) keepPremoves(0) else premoves = premoves.drop(1)
        play(next.move, isPremove = true)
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
        keepPremoves(0)
    }

    private fun think(activity: PracticeActivity) {
        thinking?.cancel()
        hint = null
        outcome = null
        this.activity = activity
        if (activity != PracticeActivity.REPLYING) keepPremoves(0)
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
        // A reply is no help, also when the solver makes it.
        val helps = activity == PracticeActivity.SOLVING && !isSolvingTrivialPosition && played.side == player
        if (helps) isAssisted = true
        pendingEvents += PracticeUiEvent.Moved(played)
        if (finishIfOver()) return false
        if (activity == PracticeActivity.SOLVING) return true

        activity = PracticeActivity.IDLE
        if (!offerTrivialSolve() && !offerDraw(advice)) {
            announce(advice)
            answerWithPremove()
        }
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
                pendingEvents += PracticeUiEvent.Asked
            }
            TrivialPositions.PLAY_ON -> return false
        }
        return true
    }

    /** Returns `true` when the opponent, who has just replied, offers a draw. */
    private fun offerDraw(advice: Advice): Boolean {
        if (!challenge.offersDraw || !advice.isCertainDraw) return false
        val moves = tree.game.history.count { it.side == player }
        if (moves < MOVES_BEFORE_DRAW_OFFER || movesSinceDeclining < MOVES_BEFORE_DRAW_OFFER) return false
        drawOffer = DrawOffer(moves, canAccept = false)
        pendingEvents += PracticeUiEvent.Asked
        restOffer()
        return true
    }

    /** Accepting takes the place of Hint and of the button that clears the premoves, just when they are wanted. */
    private fun restOffer() {
        offerRest?.cancel()
        offerRest = scope.launch {
            delay(BUTTON_REST)
            drawOffer = drawOffer?.copy(canAccept = true)
            publish()
        }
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
            drawOffer = drawOffer,
            canMove = canMove,
            canRequestReply = canRequestReply,
            canStepBack = tree.canStepBack,
            canStepForward = tree.canStepForward,
            premoves = premoves,
            possiblePremoves = if (canPremove) PremovePlan(board, player, premoves).moves else emptyList(),
            canRequestHint = canMove && !isHintResting,
        )
    }

    // endregion
}

/** Long enough for the reply to arrive on its square and stay there for about 0.3 seconds. */
private val REPLY_SHOWN = 560.milliseconds

/** How long a button that has taken the place of another one ignores taps, which may have been meant for that one. */
private val BUTTON_REST = 600.milliseconds

/** Enough to show that the player knows how to hold the draw. */
private const val MOVES_BEFORE_DRAW_OFFER = 15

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
     * catalogue and from lessons, but not for mate puzzles.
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
