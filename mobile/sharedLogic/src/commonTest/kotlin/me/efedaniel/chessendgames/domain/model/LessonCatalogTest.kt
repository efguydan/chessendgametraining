package me.efedaniel.chessendgames.domain.model

import me.efedaniel.chessendgames.data.local.LessonCatalogException
import me.efedaniel.chessendgames.data.local.parseLessonCatalog
import me.efedaniel.chessendgames.domain.model.NextInLesson.LessonFinished
import me.efedaniel.chessendgames.domain.model.NextInLesson.Position
import me.efedaniel.chessendgames.domain.model.NextInLesson.SamePosition
import me.efedaniel.chessendgames.testutil.bundledCatalog
import me.efedaniel.chessendgames.testutil.bundledLessons
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class LessonCatalogTest {
    // region The bundled lessons

    @Test
    fun everyBundledPositionIsPlayable() {
        assertEquals(listOf("pawn", "rook", "queen", "minor"), bundledLessons.groups.map { it.id })
        assertEquals(26, bundledLessons.lessons.size)
        val positions = bundledLessons.lessons.flatMap { it.positions }.map { it.endgame }
        assertEquals(103, positions.size)
        assertEquals(emptyList(), positions.filter { Game(it.fen).end() != null })
        assertEquals(emptyList(), positions.filter { it.goal == Goal.DRAW && it.mateIn != null })
    }

    @Test
    fun mainLinesEndAsTheTextSays() {
        for (lesson in bundledLessons.lessons) {
            assertEquals(Board(lesson.positions.first().endgame.fen), lesson.start)
            val end = when (lesson.id) {
                "two-bishops-mate" -> GameEnd.CHECKMATE
                "rook-pawn-draw" -> GameEnd.STALEMATE
                else -> null
            }
            assertEquals(end, Game(lesson.start, lesson.line.map { it.played }).end(), lesson.id)
        }
        val queens = bundledLessons.lessons.filter { it.line.last().played.move.promotion == PieceKind.QUEEN }
        assertEquals(listOf("breakthrough", "centurini"), queens.map { it.id })
    }

    @Test
    fun stepsCarryTheBoardAndTheNote() {
        val line = assertNotNull(bundledLessons["lucena"]).line
        assertEquals(listOf("Rd4", "Ra1", "Kc7", "Rc1+"), line.take(4).map { it.played.san })
        assertEquals("Now the king can come out.", line[2].note)
        assertNull(line[1].note)
        assertEquals("8/1PK1k3/8/8/3R4/8/8/r7 b - - 3 2", line[2].played.board.fen)
    }

    private val EndgamePosition.key get() = Board(fen).positionKey

    /** Results are kept by FEN. Solving such a position in one place must solve it in the other, for the same goal. */
    @Test
    fun positionsThatAreAlsoInTheMainCatalogueAreTheSameThere() {
        val catalogue = bundledCatalog.categories.flatMap { it.subcategories }.flatMap { it.games }.groupBy { it.key }
        val shared = bundledLessons.lessons.flatMap { it.positions }.map { it.endgame }.filter { it.key in catalogue }
        assertTrue(shared.isNotEmpty())
        for (position in shared) {
            // A lesson says nothing about composers.
            assertNull(position.composer)
            assertEquals(setOf(position), catalogue[position.key]?.map { it.copy(composer = null) }?.toSet())
        }
    }

    @Test
    fun noLessonHasAPositionTwice() {
        for (lesson in bundledLessons.lessons) {
            val keys = lesson.positions.map { it.endgame.key }
            assertEquals(keys.distinct(), keys, lesson.id)
        }
    }

    // endregion

    // region What comes next

    private fun lesson(id: String, positions: Int) = Lesson(
        id = id,
        name = id,
        otherNames = emptyList(),
        idea = "",
        paragraphs = emptyList(),
        mistake = "",
        positions = List(positions) { LessonPosition("", "", EndgamePosition("$id$it", Goal.DRAW, mateIn = null)) },
        start = Board("4k3/8/8/8/8/8/8/4K3 w - - 0 1"),
        line = emptyList(),
    )

    private val catalog = LessonCatalog(
        listOf(
            LessonGroup("1", "One", listOf(lesson("a", positions = 4), lesson("b", positions = 1))),
            LessonGroup("2", "Two", listOf(lesson("c", positions = 1))),
        ),
    )

    private fun solved(vararg fens: String) = PlayerProgress(attempts = fens.associateWith { Attempt.Solved(9) })
    private fun id(index: Int) = LessonPositionId("a", index)
    private val wholeLesson = arrayOf("a0", "a1", "a2", "a3")

    private fun next(after: Int, progress: PlayerProgress, wasFinished: Boolean = false) =
        catalog.next(id(after), progress, wasFinished)

    @Test
    fun findsLessonsAndPositions() {
        assertEquals(listOf("a", "b", "c"), catalog.lessons.map { it.id })
        assertEquals("b", catalog["b"]?.id)
        assertNull(catalog["d"])
        assertEquals("a2", catalog[id(2)].endgame.fen)
    }

    @Test
    fun neighboursStayInTheLesson() {
        assertEquals(id(1), catalog.positionAfter(id(0)))
        assertEquals(id(2), catalog.positionBefore(id(3)))
        assertNull(catalog.positionAfter(id(3)))
        assertNull(catalog.positionBefore(id(0)))
    }

    @Test
    fun anUnfinishedLessonIsLookedForAllAround() {
        val (a, b, c) = catalog.lessons
        assertEquals(b, catalog.unfinishedLessonAfter(a, solved()))
        assertEquals(c, catalog.unfinishedLessonAfter(a, solved("b0")))
        assertEquals(a, catalog.unfinishedLessonAfter(b, solved("a0", "c0")))
        // Not the lesson itself, finished or not.
        assertNull(catalog.unfinishedLessonAfter(a, solved("b0", "c0")))
    }

    @Test
    fun nextIsTheNextUnsolvedPosition() {
        assertEquals(Position(id(1)), next(after = 0, solved("a0")))
        assertEquals(Position(id(3)), next(after = 1, solved("a1", "a2")))
        // Around to the ones before it.
        assertEquals(Position(id(0)), next(after = 2, solved("a1", "a2", "a3")))
        assertEquals(Position(id(1)), next(after = 3, solved("a0", "a3")))
    }

    @Test
    fun aFailedPositionIsNotSolved() {
        val progress = PlayerProgress(attempts = mapOf("a0" to Attempt.Solved(9), "a1" to Attempt.Failed))
        assertEquals(Position(id(1)), next(after = 0, progress))
    }

    @Test
    fun aPositionSolvedWithHelpStaysOpen() {
        // The others come first.
        assertEquals(Position(id(2)), next(after = 1, solved("a0", "a3")))
        assertEquals(Position(id(0)), next(after = 1, solved("a2", "a3")))
        assertEquals(SamePosition, next(after = 1, solved("a0", "a2", "a3")))
        assertEquals(SamePosition, catalog.next(LessonPositionId("b", 0), solved(), wasFinished = false))
    }

    @Test
    fun theLastSolvedPositionFinishesTheLesson() {
        for (index in 0..3) {
            assertEquals(LessonFinished(catalog["b"]), next(after = index, solved(*wholeLesson)))
        }
    }

    @Test
    fun theNextLessonIsTheNextUnfinishedOne() {
        assertEquals(LessonFinished(catalog["c"]), next(after = 3, solved(*wholeLesson, "b0")))
        // Around to the ones before it.
        assertEquals(
            LessonFinished(catalog["a"]),
            catalog.next(LessonPositionId("c", 0), solved("a0", "b0", "c0"), wasFinished = false),
        )
        assertEquals(LessonFinished(nextLesson = null), next(after = 3, solved(*wholeLesson, "b0", "c0")))
    }

    @Test
    fun aFinishedLessonIsReplayedInOrder() {
        val progress = solved(*wholeLesson)
        val order = (0..3).map { next(after = it, progress, wasFinished = true) }
        assertEquals(
            listOf(Position(id(1)), Position(id(2)), Position(id(3)), LessonFinished(catalog["b"])),
            order,
        )
        // Cleared on another device in the meantime, so nothing is finished any more.
        assertEquals(Position(id(0)), next(after = 3, solved("a3"), wasFinished = true))
    }

    // endregion

    // region Files with mistakes

    private val file = """
        {
          "version": 1,
          "groups": [{"id": "pawn", "name": "Pawn endings"}, {"id": "rook", "name": "Rook endings"}],
          "lessons": [{
            "id": "corner", "group": "pawn", "name": "The corner", "otherNames": [], "idea": "Reach the corner.",
            "paragraphs": ["One.", "Two."], "mistake": "The typical mistake is to run.",
            "positions": [
              {"fen": "8/2k5/K7/P7/8/8/8/8 b - - 0 1", "goal": "draw", "title": "Run", "hint": "Where to?"},
              {"fen": "8/8/8/8/8/2k5/8/K2Q4 w - - 0 1", "goal": "win", "mateIn": 9, "title": "Win", "hint": "Check."}
            ],
            "line": [{"move": "Kb8", "note": "In time."}, {"move": "Kb6", "note": ""}]
          }]
        }
    """.trimIndent()

    @Test
    fun readsTheFile() {
        val (pawn, rook) = parseLessonCatalog(file).groups
        assertEquals(emptyList(), rook.lessons)
        val lesson = pawn.lessons.single()
        assertEquals("The typical mistake is to run.", lesson.mistake)
        assertEquals(
            listOf(
                LessonPosition("Run", "Where to?", EndgamePosition("8/2k5/K7/P7/8/8/8/8 b - - 0 1", Goal.DRAW, null)),
                LessonPosition("Win", "Check.", EndgamePosition("8/8/8/8/8/2k5/8/K2Q4 w - - 0 1", Goal.CHECKMATE, 9)),
            ),
            lesson.positions,
        )
        assertEquals(listOf("In time.", null), lesson.line.map { it.note })
    }

    @Test
    fun refusesFilesWithMistakes() {
        fun refuses(old: String, new: String, reason: String) {
            assertContains(file, old)
            val error = assertFailsWith<LessonCatalogException>("$old -> $new") {
                parseLessonCatalog(file.replaceFirst(old, new))
            }
            assertContains(error.message.orEmpty(), reason)
        }
        refuses("\"group\": \"pawn\"", "\"group\": \"queen\"", reason = "queen")
        refuses("\"id\": \"rook\"", "\"id\": \"pawn\"", reason = "pawn")
        // Not legal, not written as it should be, and no move at all.
        for (move in listOf("Kb7", "Kb8+", "kb8", "Kcb8", "")) {
            refuses("\"Kb8\"", "\"$move\"", reason = "no move $move in corner")
        }
        refuses("8/2k5/K7/P7", "8/2k5/K7/P8", reason = "corner")
        refuses("K2Q4 w", "3Q4 w", reason = "corner")
        refuses("\"goal\": \"draw\"", "\"goal\": \"checkmate\"", reason = "checkmate")
        refuses("\"mateIn\"", "\"matein\"", reason = "matein")
        refuses("\"version\": 1", "\"version\": 2", reason = "version 2")
        refuses("{", "", reason = "")

        val lesson = file.substringAfter("\"lessons\": [").substringBeforeLast("]")
        refuses(lesson, "$lesson, $lesson", reason = "corner")
    }

    // endregion
}
