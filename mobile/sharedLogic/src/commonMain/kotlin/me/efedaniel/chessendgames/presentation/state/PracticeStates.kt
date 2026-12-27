package me.efedaniel.chessendgames.presentation.state

import me.efedaniel.chessendgames.domain.model.Board
import me.efedaniel.chessendgames.domain.model.GameEnd
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.model.PlayedMove
import me.efedaniel.chessendgames.domain.model.Premove
import me.efedaniel.chessendgames.domain.model.Square
import kotlin.native.ObjCName

public enum class PracticeActivity {
    IDLE,

    /** The opponent is choosing a reply, or has just replied and the player's premove is about to answer it. */
    REPLYING,
    FINDING_HINT,

    /** The app is playing both sides. */
    SOLVING,
}

public data class PracticeOutcome(
    val end: GameEnd,
    val goalAchieved: Boolean,
    /** A hint, the solver or manual moves were used, so the result does not count. */
    val isAssisted: Boolean,
    /** The position was solved before, and this took fewer moves. */
    val isNewBest: Boolean,
    val halfMoves: Int,
)

/** A move the player tried. */
public data class TriedMove(
    /** Names the move in [PracticeUiAction.GoToMove] and [PracticeUiAction.RemoveMove]. */
    val id: Int,
    val played: PlayedMove,
)

/** One move of the current line. */
public data class LineMove(
    val id: Int,
    val played: PlayedMove,
    /** Every move tried in the same position, oldest first, including this one. */
    val alternatives: List<TriedMove>,
)

/** The opponent offers a draw, and waits for an answer. */
public data class DrawOffer(
    /** How many moves the player has made in the current line. */
    val moves: Int,
    /** Not right after the offer has come, so that a late tap on a button in the same place does not end the game. */
    val canAccept: Boolean,
)

public data class PracticeUiState(
    val board: Board,
    /** Moves the player can make now, for the side to move. Empty while they have to wait. */
    val legalMoves: List<Move>,
    val activity: PracticeActivity,
    val hint: Move?,
    /** Set when the game has just been played to its end, and cleared when the player steps through the line. */
    val outcome: PracticeOutcome?,
    /** Why the shown position is over, however the player got there. */
    val end: GameEnd?,
    /** The current line from its first move, continuing past the shown position to its end. */
    val line: List<LineMove>,
    /** The move in [line] that led to the shown position, or -1 at the start. */
    val currentIndex: Int,
    val isAssisted: Boolean,
    /** The player moves both sides. */
    val isManual: Boolean,
    /** The app should ask whether to finish a trivially won position automatically. */
    val isAskingToSolveTrivialPosition: Boolean,
    /** Set while the player has to accept or decline. Never at the same time as the question above. */
    val drawOffer: DrawOffer?,
    val canMove: Boolean,
    /**
     * It is the opponent's turn and nothing is coming, as after stepping back or a failed search. The player can ask
     * for a reply with [PracticeUiAction.RequestReply], or move for the opponent.
     */
    val canRequestReply: Boolean,
    val canStepBack: Boolean,
    val canStepForward: Boolean,
    /** The moves that wait for the opponent's reply, in order. */
    val premoves: List<Premove>,
    /**
     * What [PracticeUiAction.Premove] can add now, whatever stands in the way. Empty unless the opponent is thinking.
     * A move from where the premoves leave a piece joins the end of the queue. A move from where the piece really
     * stands replaces its premoves.
     */
    val possiblePremoves: List<Move>,
    /** Not right after the last premove has gone, so that a late tap on a button to clear it asks for no hint. */
    val canRequestHint: Boolean,
) {
    /** One of the two questions is open, and nothing can be played or stepped through until it is answered. */
    val isAsking: Boolean get() = isAskingToSolveTrivialPosition || drawOffer != null

    val lastMove: Move? get() = line.getOrNull(currentIndex)?.played?.move

    /** [hint] in chess notation, such as `Kg4`. */
    val hintSan: String? get() = hint?.let(board::san)

    public fun legalMoves(@ObjCName("from") square: Square): List<Move> = legalMoves.filter { it.from == square }
}

/** What the player can do. An action that does not fit the current state is ignored. */
public sealed class PracticeUiAction {
    /** Lets the opponent move first when the player has the other side. */
    public data object Begin : PracticeUiAction()
    public data class Play(val move: Move) : PracticeUiAction()

    /** Asks the opponent to move, when [PracticeUiState.canRequestReply] says they are waiting to be asked. */
    public data object RequestReply : PracticeUiAction()
    public data object RequestHint : PracticeUiAction()

    /** Plays both sides to the end. Interrupts the opponent when they are thinking. */
    public data object Solve : PracticeUiAction()

    /** Stops solving or looking for a hint, and hands the position back to the player. */
    public data object Stop : PracticeUiAction()
    public data class SetManual(val isManual: Boolean) : PracticeUiAction()
    public data class AnswerTrivialSolve(val isAccepted: Boolean) : PracticeUiAction()

    /**
     * Accepting ends the game, once [DrawOffer.canAccept] allows it. After declining, the offer comes again when the
     * player has made 15 more moves.
     */
    public data class AnswerDrawOffer(val isAccepted: Boolean) : PracticeUiAction()
    public data object Restart : PracticeUiAction()

    // Going to another move interrupts the opponent when they are thinking.
    public data object StepBack : PracticeUiAction()
    public data object StepForward : PracticeUiAction()
    public data object GoToStart : PracticeUiAction()
    public data object GoToEnd : PracticeUiAction()
    public data class GoToMove(val id: Int) : PracticeUiAction()

    /** Removes a move and everything after it. */
    public data class RemoveMove(val id: Int) : PracticeUiAction()

    /** Queues one of [PracticeUiState.possiblePremoves]. */
    public data class Premove(val move: Move) : PracticeUiAction()

    /** Removes a premove and the ones after it. */
    public data class RemovePremove(val id: Int) : PracticeUiAction()
    public data object ClearPremoves : PracticeUiAction()

    /** Keeps the next premove back while a finger rests on the button that clears them. */
    public data class HoldPremoves(val isHeld: Boolean) : PracticeUiAction()

    /**
     * The player cannot see the board, for example because another app is in front. No premove is played until they
     * are back and have had the usual time to see the reply.
     */
    public data class SetAway(val isAway: Boolean) : PracticeUiAction()
}

/** Something that happened once. The state already shows it when the event arrives. */
public sealed class PracticeUiEvent {
    public data class Moved(val played: PlayedMove, val isPremove: Boolean = false) : PracticeUiEvent()

    /** The player has been asked one of the two questions, as [PracticeUiState.isAsking] says. */
    public data object Asked : PracticeUiEvent()
    public data class Noticed(val notice: PracticeNotice) : PracticeUiEvent()
    public data class Finished(val outcome: PracticeOutcome) : PracticeUiEvent()
}

public sealed class PracticeNotice {
    /** The player can force mate in [moves]. */
    public data class MateAvailable(val moves: Int) : PracticeNotice()

    /** The opponent can force mate in [moves]. */
    public data class FacingMate(val moves: Int) : PracticeNotice()
    public data object WinNoLongerForced : PracticeNotice()
    public data object TablebaseUnavailable : PracticeNotice()
    public data object EngineFailed : PracticeNotice()

    /** After the opponent's reply [premove] was not legal, so all [count] premoves are gone. */
    public data class PremoveNotPossible(val premove: Premove, val count: Int) : PracticeNotice()
}
