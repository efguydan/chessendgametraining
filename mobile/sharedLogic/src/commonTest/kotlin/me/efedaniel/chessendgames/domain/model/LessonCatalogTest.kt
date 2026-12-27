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

    @Test
    fun theStartAndTheStepsCarryTheirMarks() {
        fun square(name: String) = assertNotNull(Square.of(name))

        val pawn = assertNotNull(bundledLessons["square-of-the-pawn"])
        val marks = listOf(pawn.startMarks) + pawn.line.map { it.marks }
        assertEquals(
            LessonMarks(
                area = LessonArea(square("a5"), square("e1")),
                squares = emptyList(),
                arrows = listOf(listOf(square("f6"), square("e5"))),
                spoken = "The square of the pawn: a5 to e1. The king can step in, from f6 to e5.",
            ),
            marks[0],
        )
        // The king can step in whenever it is White's turn.
        assertEquals(List(8) { it % 2 == 0 }, marks.map { it?.arrows?.isNotEmpty() })
        assertEquals(LessonArea(square("a2"), square("b1")), marks.last()?.area)

        val lucena = assertNotNull(bundledLessons["lucena"])
        assertNull(lucena.startMarks)
        val ways = lucena.line.map { it.marks?.arrows.orEmpty().size }
        assertEquals(listOf(0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0), ways)
        // The note says it already.
        assertNull(lucena.line.first().marks?.spoken)
    }

    @Test
    fun threeLessonsNeedNoMarks() {
        val without = bundledLessons.lessons.filter { lesson ->
            lesson.startMarks == null && lesson.line.all { it.marks == null }
        }
        assertEquals(listOf("breakthrough", "back-rank-defence", "queen-against-pawn"), without.map { it.id })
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
        startMarks = null,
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
            "line": [{"move": "Kb8", "note": "In time."}, {"move": "Kb6", "note": ""}],
            "marks": [
              {"from": 0, "to": 1, "area": "a8 b7", "squares": "a8 b8", "spoken": "The corner."},
              {"from": 2, "to": 2, "arrows": ["b8 a8 b8", "b6 a6"]}
            ]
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

        val (a6, b6) = listOf(Square(file = 0, rank = 5), Square(file = 1, rank = 5))
        val (b7, a8, b8) = listOf(Square(file = 1, rank = 6), Square(file = 0, rank = 7), Square(file = 1, rank = 7))
        val corner = LessonMarks(LessonArea(a8, b7), listOf(a8, b8), arrows = emptyList(), spoken = "The corner.")
        val ways = listOf(listOf(b8, a8, b8), listOf(b6, a6))
        assertEquals(corner, lesson.startMarks)
        assertEquals(
            listOf(corner, LessonMarks(area = null, squares = emptyList(), arrows = ways, spoken = null)),
            lesson.line.map { it.marks },
        )
    }

    private fun refuses(old: String, new: String, reason: String) {
        assertContains(file, old)
        val error = assertFailsWith<LessonCatalogException>("$old -> $new") {
            parseLessonCatalog(file.replaceFirst(old, new))
        }
        assertContains(error.message.orEmpty(), reason)
    }

    @Test
    fun refusesFilesWithMistakes() {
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

    @Test
    fun refusesMarksWithMistakes() {
        // Squares that do not exist.
        for (area in listOf("a9 b7", "i8 b7", "a8 B7", "a8  b7", "")) {
            refuses("\"a8 b7\"", "\"$area\"", reason = "no square")
        }
        refuses("\"a8 b8\"", "\"a8 b0\"", reason = "no square b0")
        refuses("b8 a8 b8", "b8 a8 b9", reason = "no square b9")
        // An area needs two corners, and an arrow has to lead somewhere.
        refuses("\"a8 b7\"", "\"a8\"", reason = "no area")
        refuses("\"a8 b7\"", "\"a8 b7 c6\"", reason = "no area")
        refuses("b6 a6", "b6", reason = "no way")
        refuses("b6 a6", "b6 b6", reason = "no way")
        refuses("b6 a6", "b8 a8 b8", reason = "twice")
        refuses("\"a8 b8\"", "\"a8 a8\"", reason = "twice")
        // Nothing to see, or too much.
        refuses(""""arrows": ["b8 a8 b8", "b6 a6"]""", """"arrows": []""", reason = "empty")
        refuses("\"The corner.\"", "\"\"", reason = "empty")
        refuses(""""area": "a8 b7", "squares": "a8 b8", """, "", reason = "one or two kinds")
        refuses(""""spoken":""", """"arrows": ["b8 a8"], "spoken":""", reason = "one or two kinds")
        refuses("\"arrows\"", "\"arrow\"", reason = "arrow")
        // Steps that do not exist, or have marks already.
        for (steps in listOf(""""from": 2, "to": 3""", """"from": 3, "to": 2""", """"from": 1, "to": 2""")) {
            refuses(""""from": 2, "to": 2""", steps, reason = "marks from")
        }
        refuses(""""from": 0""", """"from": -1""", reason = "marks from -1")
        refuses("\"marks\"", "\"mark\"", reason = "mark")
    }

    // endregion
}
