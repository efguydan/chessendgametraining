package me.efedaniel.chessendgames.data.repository

import io.ktor.client.HttpClient
import io.ktor.client.engine.HttpClientEngine
import io.ktor.client.plugins.HttpTimeout
import io.ktor.client.plugins.UserAgent
import io.ktor.client.request.get
import io.ktor.client.request.header
import io.ktor.client.request.parameter
import io.ktor.client.statement.bodyAsText
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlin.time.Duration.Companion.minutes
import kotlin.time.TimeMark
import kotlin.time.TimeSource

@Serializable
internal data class TablebaseResult(val category: String, val dtm: Int? = null, val moves: List<Candidate>) {
    @Serializable
    data class Candidate(
        val uci: String,
        /** Outcome for the side to move *after* this move, so `loss` means the move wins. */
        val category: String,
        val dtm: Int? = null,
    )
}

internal interface Tablebase {
    /**
     * Looks up a position with up to [MAXIMUM_PIECES] pieces. Throws when the tablebase cannot be reached.
     *
     * @return `null` when the tablebase wants to be left alone for a while, which is no reason to give up on it.
     */
    suspend fun lookup(fen: String): TablebaseResult?

    companion object {
        const val MAXIMUM_PIECES = 7
    }
}

/** How the app names itself to the services it uses, such as `ChessEndgamesTraining/1.0`. */
internal data class AppUserAgent(val value: String)

/**
 * Lichess's public tablebase, which covers every position with up to seven pieces.
 *
 * Lichess asks for one request at a time, and for a full minute of silence after it answers "too many requests".
 * Use one instance for the whole app, because the limits count for all of it.
 */
internal class LichessTablebase(
    engine: HttpClientEngine,
    userAgent: AppUserAgent,
    private val timeSource: TimeSource,
) : Tablebase {

    private val client = HttpClient(engine) {
        install(UserAgent) { agent = userAgent.value }
        install(HttpTimeout) {
            connectTimeoutMillis = TIMEOUT_MILLIS
            socketTimeoutMillis = TIMEOUT_MILLIS
        }
    }
    private val json = Json { ignoreUnknownKeys = true }

    private val oneAtATime = Mutex()
    private var silentUntil: TimeMark? = null

    override suspend fun lookup(fen: String): TablebaseResult? = oneAtATime.withLock {
        if (silentUntil?.hasNotPassedNow() == true) return null
        val response = client.get("https://tablebase.lichess.org/standard") {
            parameter("fen", fen)
            // The same for everybody. Left out, iOS fills in the languages of the player. The app's privacy policy
            // says what a request tells Lichess.
            header(HttpHeaders.AcceptLanguage, "en")
        }
        if (response.status == HttpStatusCode.TooManyRequests) {
            silentUntil = timeSource.markNow() + 1.minutes
            return null
        }
        check(response.status == HttpStatusCode.OK) { "tablebase answered ${response.status}" }
        json.decodeFromString<TablebaseResult>(response.bodyAsText())
    }

    private companion object {
        /** Short, because the engine is waiting to answer instead. */
        const val TIMEOUT_MILLIS = 3_000L
    }
}
