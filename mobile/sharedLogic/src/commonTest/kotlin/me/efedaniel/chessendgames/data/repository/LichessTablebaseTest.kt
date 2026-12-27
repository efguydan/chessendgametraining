package me.efedaniel.chessendgames.data.repository

import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockEngineConfig
import io.ktor.client.engine.mock.MockRequestHandler
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.delay
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Duration.Companion.seconds
import kotlin.time.TestTimeSource

private const val ANSWER = """{"checkmate":false,"dtz":17,"dtm":17,"category":"win","moves":[
    {"uci":"c1e3","san":"Qe3","dtm":-16,"category":"loss"},
    {"uci":"c1c8","san":"Qc8+","dtm":null,"category":"draw"}]}"""

class LichessTablebaseTest {
    private val fen = "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1"
    private val time = TestTimeSource()

    private fun TestScope.engine(handler: MockRequestHandler) = MockEngine(
        MockEngineConfig().apply {
            dispatcher = StandardTestDispatcher(testScheduler)
            addHandler(handler)
            reuseHandlers = true
        },
    )

    private fun tablebase(engine: MockEngine) = LichessTablebase(engine, AppUserAgent("TestApp/1.0"), time)

    @Test
    fun readsTheAnswer() = runTest {
        val engine = engine { respond(ANSWER) }
        val candidates = listOf(
            TablebaseResult.Candidate("c1e3", "loss", dtm = -16), TablebaseResult.Candidate("c1c8", "draw", dtm = null),
        )
        assertEquals(TablebaseResult("win", dtm = 17, candidates), tablebase(engine).lookup(fen))
        val request = engine.requestHistory.single()
        assertEquals("tablebase.lichess.org/standard", request.url.host + request.url.encodedPath)
        assertEquals(fen, request.url.parameters["fen"])
        assertEquals("TestApp/1.0", request.headers[HttpHeaders.UserAgent])
    }

    /** Without this header, iOS sends the languages of the player. */
    @Test
    fun asksInTheSameLanguageForEveryPlayer() = runTest {
        val engine = engine { respond(ANSWER) }
        tablebase(engine).lookup(fen)
        assertEquals(listOf("en"), engine.requestHistory.single().headers.getAll(HttpHeaders.AcceptLanguage))
    }

    @Test
    fun failsWhenTheServiceIsBroken() = runTest {
        val tablebase = tablebase(engine { respond("{}", HttpStatusCode.ServiceUnavailable) })
        assertFailsWith<IllegalStateException> { tablebase.lookup(fen) }
    }

    @Test
    fun asksOneQuestionAtATime() = runTest {
        var running = 0
        var mostRunning = 0
        val engine = engine {
            running += 1
            mostRunning = maxOf(mostRunning, running)
            delay(100.milliseconds)
            running -= 1
            respond(ANSWER)
        }
        val tablebase = tablebase(engine)
        val answers = List(3) { async { tablebase.lookup(fen) } }.awaitAll()
        assertEquals(3, answers.filterNotNull().size)
        assertEquals(1, mostRunning)
    }

    @Test
    fun staysSilentForAMinuteAfterTooManyRequests() = runTest {
        var isBusy = true
        val engine = engine { if (isBusy) respond("", HttpStatusCode.TooManyRequests) else respond(ANSWER) }
        val tablebase = tablebase(engine)

        // The second was already waiting for its turn when the refusal came.
        assertEquals(listOf(null, null), List(2) { async { tablebase.lookup(fen) } }.awaitAll())
        assertEquals(1, engine.requestHistory.size)

        isBusy = false
        time += 59.seconds
        assertNull(tablebase.lookup(fen))
        assertEquals(1, engine.requestHistory.size)

        time += 1.seconds
        assertNotNull(tablebase.lookup(fen))
        assertEquals(2, engine.requestHistory.size)
    }
}
