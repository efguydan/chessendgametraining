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
import kotlin.test.assertTrue

class MoveAdvisorTest {
    private val queenEnding = "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1"

    private class FakeEngine(
        private val move: String,
        private val score: EngineScore = EngineScore.Centipawns(0),
    ) : ChessEngine {
        override suspend fun bestMove(fen: String, moves: List<Move>, limit: SearchLimit) =
            EngineReply(Move.of(move)!!, score)
    }

    private suspend fun advise(fen: String, engine: ChessEngine, tablebase: TablebaseResult?): Advice =
        MoveAdvisor(engine, FakeTablebase(tablebase))
            .advise(Game(fen), useTablebase = true, SearchLimit(depth = 1, milliseconds = 1))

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

    @Test
    fun fallsBackToTheEngineOffline() = runTest {
        val advice = advise(queenEnding, FakeEngine("c1e3", EngineScore.Mate(9)), tablebase = null)
        assertEquals("c1e3", advice.move.uci)
        assertEquals(9, advice.mateIn)
        assertTrue(advice.tablebaseFailed)
    }

    @Test
    fun skipsTheTablebaseForLargePositions() = runTest {
        val advice = advise("4k3/pppp4/8/8/8/8/PPPP4/4K3 w - - 0 1", FakeEngine("a2a4"), tablebase = null)
        assertEquals("a2a4", advice.move.uci)
        assertFalse(advice.tablebaseFailed)
    }
}
