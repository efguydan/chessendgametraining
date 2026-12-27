package me.efedaniel.chessendgames.domain.model

import me.efedaniel.chessendgames.data.local.ProgressCodec
import me.efedaniel.chessendgames.testutil.bundledCatalog
import me.efedaniel.chessendgames.testutil.bundledLessons
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PlayerProgressTest {
    private fun progress(vararg attempts: Pair<String, Attempt>) = PlayerProgress(attempts = mapOf(*attempts))

    @Test
    fun recordKeepsTheBestResult() {
        val results = listOf(
            Attempt.Failed, Attempt.Solved(21), Attempt.Solved(25), Attempt.Failed, Attempt.Solved(17),
        ).runningFold(PlayerProgress()) { progress, attempt -> progress.recording(attempt, "a") }.map { it["a"] }
        val best = Attempt.Solved(21)
        assertEquals(listOf(null, Attempt.Failed, best, best, best, Attempt.Solved(17)), results)
    }

    @Test
    fun mergeIsTheSameInEveryOrder() {
        val phone = progress("a" to Attempt.Solved(9), "b" to Attempt.Failed, "c" to Attempt.Failed)
        val tablet = progress("a" to Attempt.Solved(7), "b" to Attempt.Solved(30), "d" to Attempt.Failed)
        val merged = phone.joining(tablet)
        assertEquals(merged, tablet.joining(phone))
        assertEquals(merged, merged.joining(phone))
        assertEquals(
            mapOf(
                "a" to Attempt.Solved(7), "b" to Attempt.Solved(30), "c" to Attempt.Failed, "d" to Attempt.Failed,
            ),
            merged.attempts,
        )
    }

    @Test
    fun resetIsNotUndoneByAnotherDevice() {
        val tablet = progress("a" to Attempt.Solved(7))
        val phone = tablet.cleared(onEveryDevice = true)
        assertTrue(phone.joining(tablet).attempts.isEmpty())
        assertTrue(tablet.joining(phone).attempts.isEmpty())
    }

    @Test
    fun resetOfThisDeviceIsUndoneByTheOthers() {
        val tablet = progress("a" to Attempt.Solved(7))
        val phone = tablet.cleared(onEveryDevice = false)
        assertTrue(phone.attempts.isEmpty())
        assertEquals(tablet, phone.joining(tablet))
    }

    @Test
    fun resetsDoNotConcernProgressFromElsewhere() {
        val home = PlayerProgress(generation = 3, mapOf("a" to Attempt.Solved(7)), lineage = "home")
        for (generation in listOf(0, 3, 8)) {
            val phone = PlayerProgress(generation, mapOf("b" to Attempt.Solved(5)), lineage = "phone")
            val both = PlayerProgress(3, mapOf("a" to Attempt.Solved(7), "b" to Attempt.Solved(5)), lineage = "home")
            assertEquals(both, phone.joining(home))
        }
    }

    @Test
    fun everyResultFitsInICloud() {
        val catalogue = bundledCatalog.categories.flatMap { it.subcategories }.flatMap { it.games }
        val progress = (catalogue + bundledLessons.lessons.flatMap { it.positions }.map { it.endgame })
            .fold(PlayerProgress()) { progress, game -> progress.recording(Attempt.Solved(100), game.fen) }
        val text = ProgressCodec.encode(progress)
        assertTrue(text.encodeToByteArray().size < 500_000)
        assertEquals(progress, ProgressCodec.decode(text))
    }

    @Test
    fun storedFormatStaysReadable() {
        val stored = """{"generation":2,"results":{"a":17,"b":-1}}"""
        val progress = PlayerProgress(generation = 2, mapOf("a" to Attempt.Solved(17), "b" to Attempt.Failed))
        assertEquals(progress, ProgressCodec.decode(stored))
        assertEquals(stored, ProgressCodec.encode(progress))
        val named = PlayerProgress(generation = 2, progress.attempts, lineage = "home")
        assertEquals("""{"generation":2,"results":{"a":17,"b":-1},"lineage":"home"}""", ProgressCodec.encode(named))
        assertEquals(named, ProgressCodec.decode(ProgressCodec.encode(named)))
        assertNull(ProgressCodec.decode("not progress"))
    }

    @Test
    fun countsSolvedPositions() {
        fun game(fen: String) = EndgamePosition(fen, Goal.CHECKMATE, mateIn = null)
        val rooks = EndgameSubcategory("rooks", listOf(game("a"), game("b")))
        val pawns = EndgameSubcategory("pawns", listOf(game("c"), game("d")))
        val progress = progress("a" to Attempt.Solved(3), "b" to Attempt.Failed, "c" to Attempt.Solved(5))
        assertEquals(1, progress.solvedCount(rooks))
        val all = EndgameCategory("all", listOf(rooks, pawns))
        assertEquals(2, progress.solvedCount(all))

        val lessons = LessonCatalog(emptyList())
        assertEquals(2, progress.solvedCount(PositionCatalog(listOf(all), matePuzzles = emptyList()), lessons))
        // The result of a position that is no longer there is kept, but does not count.
        val withoutPawns = PositionCatalog(listOf(EndgameCategory("all", listOf(rooks))), matePuzzles = emptyList())
        assertEquals(1, progress.solvedCount(withoutPawns, lessons))
        assertEquals(Attempt.Solved(5), progress["c"])
    }

    @Test
    fun followsThePlayerThroughALesson() {
        val lucena = assertNotNull(bundledLessons["lucena"])
        val fens = lucena.positions.map { it.endgame.fen }
        var progress = progress(fens[0] to Attempt.Solved(41), fens[1] to Attempt.Failed, fens[2] to Attempt.Solved(9))
        assertEquals(2, progress.solvedCount(lucena))
        assertFalse(progress.isFinished(lucena))
        assertEquals(LessonPositionId("lucena", 1), progress.firstUnsolvedPosition(lucena))
        assertEquals(0, progress.finishedCount(bundledLessons))

        progress = fens.fold(progress) { current, fen -> current.recording(Attempt.Solved(20), fen) }
        assertEquals(5, progress.solvedCount(lucena))
        assertTrue(progress.isFinished(lucena))
        assertNull(progress.firstUnsolvedPosition(lucena))
        assertEquals(1, progress.finishedCount(bundledLessons))
    }

    @Test
    fun aPositionInBothPlacesSharesItsResult() {
        val saavedra = "8/8/1KP5/3r4/8/8/8/k7 w - - 0 1"
        val lesson = assertNotNull(bundledLessons["rook-against-pawn"])
        val category = bundledCatalog.categories.single { category ->
            category.subcategories.any { subcategory -> subcategory.games.any { it.fen == saavedra } }
        }
        val progress = progress(saavedra to Attempt.Solved(51))
        assertEquals(1, progress.solvedCount(category))
        assertEquals(1, progress.solvedCount(lesson))
        assertEquals(1, progress.solvedCount(bundledCatalog, bundledLessons))
    }
}
