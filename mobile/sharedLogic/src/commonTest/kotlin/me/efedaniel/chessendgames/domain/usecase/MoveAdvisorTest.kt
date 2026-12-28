package me.efedaniel.chessendgames.domain.usecase

import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.data.repository.TablebaseResult
import me.efedaniel.chessendgames.data.repository.TablebaseResult.Candidate
import me.efedaniel.chessendgames.domain.model.Game
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.testutil.FakeTablebase
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

class MoveAdvisorTest {
    private val queenEnding = "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1"

    private class FakeEngine(
        private val move: String,
        private val score: EngineScore = EngineScore.Centipawns(0),
    ) : ChessEngine {
        var limit: SearchLimit? = null

        override suspend fun bestMove(fen: String, moves: List<Move>, limit: SearchLimit): EngineReply {
            this.limit = limit
            return EngineReply(Move.of(move)!!, score)
        }
    }

    private suspend fun advise(
        fen: String, engine: ChessEngine, tablebase: TablebaseResult?, enough: EngineScore? = null,
    ): Advice = MoveAdvisor(engine, FakeTablebase(tablebase))
        .advise(Game(fen), useTablebase = true, SearchLimit(depth = 1, milliseconds = 1, enough))

    @Test
    fun takesTheTablebaseMoveWhenEveryWinIsMeasured() = runTest {
        val result = TablebaseResult(
            "win", dtm = 17, listOf(Candidate("c1e3", "loss", dtm = -16), Candidate("c1d1", "loss", dtm = -18)),
        )
        val advice = advise(queenEnding, FakeEngine("c1a1"), result)
        assertEquals("c1e3", advice.move.uci)
        assertEquals(8, advice.mateIn)
        assertEquals(Advice.Outlook.WINNING, advice.outlook)
    }

    @Test
    fun engineChoosesAmongEqualMoves() = runTest {
        val result = TablebaseResult(
            "win",
            dtm = null,
            listOf(Candidate("c1e3", "loss"), Candidate("c1d1", "loss", dtm = -18), Candidate("c1c8", "draw")),
        )
        assertEquals("c1e3", advise(queenEnding, FakeEngine("c1e3"), result).move.uci)
        // The engine's pick would throw the win away, so the shortest known win is used instead.
        assertEquals("c1d1", advise(queenEnding, FakeEngine("c1c8"), result).move.uci)
    }

    /** King and pawn against king, with several moves that keep the draw. */
    private val drawnEnding = "8/8/8/3k4/8/3K4/3P4/8 b - - 0 1"

    @Test
    fun keepsEveryKindOfDrawAndNothingElse() = runTest {
        // With the fifty-move rule, "cursed-win" and "blessed-loss" are draws too.
        for (category in listOf("draw", "cursed-win", "blessed-loss")) {
            val result = TablebaseResult(
                category,
                moves = listOf(
                    Candidate("d5e5", "draw"),
                    Candidate("d5c5", "cursed-win", dtm = 121),
                    Candidate("d5d6", "win", dtm = 25),
                ),
            )
            // The engine's pick loses, and the draw with a distance to mate is the worse one of the two.
            assertEquals("d5e5", advise(drawnEnding, FakeEngine("d5d6"), result).move.uci)
            assertEquals("d5c5", advise(drawnEnding, FakeEngine("d5c5"), result).move.uci)
        }
    }

    @Test
    fun onlyDrawIsPlayedWithoutAnnouncingAMate() = runTest {
        val result = TablebaseResult(
            "blessed-loss",
            dtm = -122,
            listOf(Candidate("d5c5", "cursed-win", dtm = 121), Candidate("d5d6", "win", dtm = 25)),
        )
        val advice = advise(drawnEnding, FakeEngine("d5d6"), result)
        assertEquals("d5c5", advice.move.uci)
        assertEquals(Advice.Outlook.DRAWN, advice.outlook)
        assertNull(advice.mateIn)
    }

    @Test
    fun engineAndTablebaseCountMovesToMateAlike() = runTest {
        suspend fun fromTablebase(dtm: Int): Advice {
            val result = TablebaseResult("win", moves = listOf(Candidate("c1e3", "loss", dtm)))
            return advise(queenEnding, FakeEngine("c1a1"), result)
        }

        suspend fun fromEngine(mateIn: Int): Advice =
            advise(queenEnding, FakeEngine("c1e3", EngineScore.Mate(mateIn)), tablebase = null)

        // Mate in 9 is 17 half-moves. After the first of them 16 are left, and the winner makes 8 of those.
        assertEquals(8, fromTablebase(dtm = -16).mateIn)
        assertEquals(8, fromEngine(9).mateIn)
        // When the mover is the one being mated, their move does not bring the count down.
        assertEquals(-8, fromEngine(-8).mateIn)
        // The move is mate itself.
        assertNull(fromTablebase(dtm = 0).mateIn)
        assertNull(fromEngine(1).mateIn)
    }

    @Test
    fun aScoreThatIsNotEnoughMakesTheMoveDoubtful() = runTest {
        suspend fun isDoubtful(score: EngineScore, enough: EngineScore?): Boolean =
            advise(queenEnding, FakeEngine("c1e3", score), tablebase = null, enough).isDoubtful

        val enough = EngineScore.Centipawns(200)
        assertTrue(isDoubtful(EngineScore.Centipawns(199), enough))
        assertFalse(isDoubtful(EngineScore.Centipawns(200), enough))
        assertFalse(isDoubtful(EngineScore.Mate(9), enough))
        assertTrue(isDoubtful(EngineScore.Mate(-9), enough))
        // Too late for a puzzle.
        assertTrue(isDoubtful(EngineScore.Mate(4), EngineScore.Mate(3)))
        assertFalse(isDoubtful(EngineScore.Centipawns(-900), enough = null))
    }

    /** Two moves win, and the tablebase does not know how long either takes. */
    private val twoWins = TablebaseResult("win", moves = listOf(Candidate("c1e3", "loss"), Candidate("c1d1", "loss")))

    @Test
    fun doesNotSearchLongerForAResultThatIsKnown() = runTest {
        val engine = FakeEngine("c1e3", EngineScore.Centipawns(0))
        val advice = advise(queenEnding, engine, twoWins, enough = EngineScore.Centipawns(200))
        assertEquals(SearchLimit(depth = 1, milliseconds = 1), engine.limit)
        assertFalse(advice.isDoubtful)
    }

    @Test
    fun searchesForAMateInTimeWhenTheTablebaseKnowsNoDistance() = runTest {
        val enough = EngineScore.Mate(4)
        for ((move, isWin) in listOf("c1e3" to true, "c1c8" to false)) {
            for ((score, isInTime) in listOf(EngineScore.Mate(4) to true, EngineScore.Mate(5) to false)) {
                val engine = FakeEngine(move, score)
                val advice = advise(queenEnding, engine, twoWins, enough)
                assertEquals(enough, engine.limit?.enough)
                assertEquals(!isInTime, advice.isDoubtful, "$move with $score")
                assertEquals(Advice.Outlook.WINNING, advice.outlook)
                // The tablebase still has the last word on what wins.
                assertEquals("c1e3", advice.move.uci, "$move wins: $isWin")
            }
        }
        // Nothing to look for in a draw.
        val engine = FakeEngine("d5e5")
        val draw = TablebaseResult("draw", moves = listOf(Candidate("d5e5", "draw"), Candidate("d5c5", "draw")))
        assertFalse(advise(drawnEnding, engine, draw, enough).isDoubtful)
        assertNull(engine.limit?.enough)
    }

    @Test
    fun anAnswerThatSaysNothingLeavesItToTheEngine() = runTest {
        val enough = EngineScore.Centipawns(200)
        for (category in listOf("unknown", "maybe-win", "syzygy-win", "maybe-loss", "something new")) {
            val result = TablebaseResult(category, moves = listOf(Candidate("c1c8", "unknown")))
            val engine = FakeEngine("c1e3", EngineScore.Centipawns(150))
            val advice = advise(queenEnding, engine, result, enough)
            assertEquals(enough, engine.limit?.enough, category)
            assertEquals("c1e3", advice.move.uci)
            assertEquals(Advice.Outlook.WINNING, advice.outlook)
            assertTrue(advice.isDoubtful)
            assertFalse(advice.tablebaseFailed)
        }
    }

    @Test
    fun fallsBackToTheEngineOffline() = runTest {
        val advice = advise(queenEnding, FakeEngine("c1e3", EngineScore.Mate(9)), tablebase = null)
        assertEquals("c1e3", advice.move.uci)
        assertEquals(8, advice.mateIn)
        assertTrue(advice.tablebaseFailed)
    }

    @Test
    fun skipsTheTablebaseForLargePositions() = runTest {
        val advice = advise("4k3/pppp4/8/8/8/8/PPPP4/4K3 w - - 0 1", FakeEngine("a2a4"), tablebase = null)
        assertEquals("a2a4", advice.move.uci)
        assertFalse(advice.tablebaseFailed)
    }
}
