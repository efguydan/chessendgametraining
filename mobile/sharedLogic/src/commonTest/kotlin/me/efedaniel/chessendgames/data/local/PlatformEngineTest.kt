package me.efedaniel.chessendgames.data.local

import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.async
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import me.efedaniel.chessendgames.domain.model.Move
import me.efedaniel.chessendgames.domain.usecase.EngineException
import me.efedaniel.chessendgames.domain.usecase.EngineReply
import me.efedaniel.chessendgames.domain.usecase.EngineScore
import me.efedaniel.chessendgames.domain.usecase.SearchLimit
import me.efedaniel.chessendgames.testutil.FakePlatformEngine
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs

class PlatformEngineTest {
    private val engine = FakePlatformEngine()
    private val limit = SearchLimit(depth = 12, milliseconds = 3000)

    /** Starts a search and keeps its failure as a result, so that it does not end the test. */
    private fun TestScope.search(vararg moves: String, limit: SearchLimit = this@PlatformEngineTest.limit) = async(
        start = CoroutineStart.UNDISPATCHED,
    ) {
        runCatching { PlatformChessEngine(engine).bestMove("fen", moves.map { Move.of(it)!! }, limit) }
    }

    @Test
    fun handsTheAppPlainValues() = runTest {
        val reply = search("e2e4", "e7e8q")
        val search = engine.searches.single()
        assertEquals("fen", search.fen)
        assertEquals(listOf("e2e4", "e7e8q"), search.moves)
        assertEquals(12, search.depth)
        assertEquals(3000, search.milliseconds)
        search.completion.failed()
        reply.await()
    }

    @Test
    fun tellsTheAppWhichScoreIsEnough() = runTest {
        suspend fun handedOver(enough: EngineScore?): Int {
            val reply = search(limit = limit.copy(enough = enough))
            val search = engine.searches.last()
            search.completion.failed()
            reply.await()
            return search.enough
        }
        assertEquals(Int.MIN_VALUE, handedOver(null))
        assertEquals(-100, handedOver(EngineScore.Centipawns(-100)))
        assertEquals(99_997, handedOver(EngineScore.Mate(3)))
    }

    @Test
    fun ordersScores() {
        val bestLast = listOf(
            EngineScore.Mate(-1), EngineScore.Mate(-9), EngineScore.Centipawns(-9000), EngineScore.Centipawns(0),
            EngineScore.Centipawns(9000), EngineScore.Mate(9), EngineScore.Mate(1),
        )
        assertEquals(bestLast, bestLast.reversed().sorted())
    }

    @Test
    fun understandsEveryAnswer() = runTest {
        suspend fun answer(give: SearchCompletion.() -> Unit): Result<EngineReply> {
            val reply = search()
            engine.searches.last().completion.give()
            return reply.await()
        }

        val move = Move.of("e2e4")!!
        assertEquals(EngineReply(move, score = null), answer { found("e2e4") }.getOrThrow())
        assertEquals(EngineReply(move, EngineScore.Mate(-3)), answer { foundMate("e2e4", -3) }.getOrThrow())
        assertEquals(EngineReply(move, EngineScore.Centipawns(41)), answer { foundScore("e2e4", 41) }.getOrThrow())
        assertIs<EngineException>(answer { failed() }.exceptionOrNull())
        assertIs<EngineException>(answer { found("(none)") }.exceptionOrNull())
        assertEquals(0, engine.searches.sumOf { it.cancellations })
    }

    @Test
    fun cancellingStopsTheSearchAtOnce() = runTest {
        val reply = search()
        reply.cancel()
        val search = engine.searches.single()
        assertEquals(1, search.cancellations)
        search.completion.found("e2e4")
    }

    @Test
    fun ignoresASecondAnswer() = runTest {
        val reply = search()
        val completion = engine.searches.single().completion
        completion.found("e2e4")
        completion.found("d2d4")
        completion.failed()
        assertEquals("e2e4", reply.await().getOrThrow().move.uci)
    }
}
