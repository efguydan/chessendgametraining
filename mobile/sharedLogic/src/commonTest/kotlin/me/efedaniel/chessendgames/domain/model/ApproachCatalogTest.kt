package me.efedaniel.chessendgames.domain.model

import me.efedaniel.chessendgames.data.local.ApproachCatalogException
import me.efedaniel.chessendgames.data.local.parseApproachCatalog
import me.efedaniel.chessendgames.data.local.parseLessonCatalog
import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.testutil.bundledApproaches
import me.efedaniel.chessendgames.testutil.bundledCatalog
import me.efedaniel.chessendgames.testutil.bundledLessons
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue

class ApproachCatalogTest {
    // region The bundled approaches

    private val subcategories = bundledCatalog.categories.flatMapIndexed { category, it ->
        it.subcategories.indices.map { index -> SubcategoryId(category, index) }
    }

    /** By the names of the subcategories. */
    private val bundled: Map<String, Approach> = subcategories.mapNotNull { id ->
        val name = "${bundledCatalog.categories[id.category].name}: ${bundledCatalog[id].name}"
        bundledApproaches[id]?.let { name to it }
    }.toMap()

    private val shortLessons = bundled.values.filterIsInstance<Approach.ShortLesson>().distinctBy { it.id }

    @Test
    fun someSubcategoriesHaveAnApproach() {
        assertEquals(132, subcategories.size)
        assertEquals(19, bundled.values.count { it is Approach.ShortLesson })
        assertEquals(13, bundled.values.count { it is Approach.ClassicLessons })
        assertEquals(11, shortLessons.size)
        assertNull(bundled["Bishop: Two Pawns vs Bishop"])
    }

    @Test
    fun oneTextCanServeSeveralSubcategories() {
        val names = shortLessons.associate { lesson ->
            lesson.id to bundled.filterValues { it == lesson }.keys.toList()
        }
        assertEquals(
            mapOf(
                "pawn-checklist" to listOf(
                    "Pawn: Pawn vs Pawn", "Pawn: Two Pawns vs King", "Pawn: Two Pawns vs Pawn",
                    "Pawn: Two Pawns vs Two Pawns", "Pawn: Three Pawns vs Two Pawns",
                    "Pawn: Three Pawns vs Three Pawns", "Pawn: Four Pawns vs Three Pawns",
                    "Pawn: Four Pawns vs Four Pawns",
                ),
                "queen-against-bishop-or-knight" to listOf("Queen: Queen vs Knight", "Queen: Queen vs Bishop"),
            ),
            names.filterValues { it.size > 1 },
        )
    }

    @Test
    fun everyShortLessonHasThreeStepsAndAWonExample() {
        for (lesson in shortLessons) {
            assertEquals(3, lesson.steps.size, lesson.id)
            assertTrue(lesson.mistake.startsWith("The typical mistake is "), lesson.id)
            val example = lesson.example
            assertEquals(Goal.CHECKMATE, example.goal)
            assertEquals(Side.WHITE, example.start.sideToMove)
            assertTrue(example.line.size in 5..11, lesson.id)
            // It stops where the win is clear, or goes on to mate.
            val end = Game(example.start, example.line.map { it.played }).end()
            assertTrue(end == null || end == GameEnd.CHECKMATE, lesson.id)
        }
    }

    @Test
    fun onlyThePawnChecklistAsksQuestions() {
        val checklist = shortLessons.single { lesson -> lesson.steps.any { it.question != null } }
        assertEquals("pawn-checklist", checklist.id)
        assertEquals(
            listOf(
                "Can a pawn run?" to listOf("square-of-the-pawn", "breakthrough"),
                "Where does the king belong?" to
                    listOf("reti-manoeuvre", "shouldering", "key-squares", "rook-pawn-draw"),
                "Who has to move?" to
                    listOf("opposition", "distant-opposition", "outflanking", "triangulation", "trebuchet"),
            ),
            checklist.steps.map { step -> step.question to step.lessons.map { it.id } },
        )
        assertNull(checklist.classicLessons)
        assertTrue((shortLessons - checklist).flatMap { it.steps }.all { it.lessons.isEmpty() })
    }

    @Test
    fun classicLessonsComeWithASentenceWhereTheyNeedOne() {
        fun links(name: String) = assertIs<Approach.ClassicLessons>(bundled[name]).links
        val pawn = links("Pawn: Pawn vs King")
        assertEquals(listOf("key-squares", "opposition", "rook-pawn-draw"), pawn.lessons.map { it.id })
        assertNull(pawn.note)

        val rook = links("Rook-Pawn: Rook Pawn vs Rook")
        // The sentence speaks of the first two and the other four.
        assertEquals(
            listOf(
                "cutting-off-the-king", "lucena", "philidor", "back-rank-defence", "short-side-defence", "vancura",
            ),
            rook.lessons.map { it.id },
        )
        assertContains(rook.note.orEmpty(), "start with the first two. The other four show how to draw")

        val further = shortLessons.mapNotNull { lesson -> lesson.classicLessons?.let { lesson.id to it.lessons.size } }
        assertEquals(mapOf("knight-against-pawn" to 1, "pawn-against-knight" to 2), further.toMap())
    }

    @Test
    fun theKingStandsTwoStepsFromTheKnightOnADiagonal() {
        val lesson = shortLessons.single { it.id == "pawn-against-knight" }
        val step = lesson.example.line.single { it.marks != null }
        assertEquals("Kc7", step.played.san)
        assertEquals("[c7, d6, e5]", step.marks?.squares.toString())
        assertEquals("8/2K5/1P6/4n3/8/8/1k6/8", step.played.board.fen.substringBefore(" "))
    }

    // endregion

    // region Files with mistakes

    private val positions = parsePositionCatalog(
        """
        {"categories": [
          {"name": "Pawn", "subcategories": [
            {"name": "One", "games": [{"fen": "8/8/8/8/8/2k5/2p5/K7 w - - 0 1", "target": "draw"}]},
            {"name": "Two", "games": [{"fen": "8/8/8/8/8/3k4/3p4/K7 w - - 0 1", "target": "draw"}]},
            {"name": "None", "games": [{"fen": "8/8/8/8/8/4k3/4p3/K7 w - - 0 1", "target": "draw"}]}
          ]},
          {"name": "Rook", "subcategories": [
            {"name": "One", "games": [{"fen": "8/8/8/8/8/2k5/8/K6r w - - 0 1", "target": "draw"}]}
          ]}
        ]}
        """,
        "[]",
        """{"version": 1, "composers": {}}""",
        """{"version": 1, "corrections": {"8/8/8/8/8/4k3/4p3/K7 w - - 0 1": {"hide": true, "reason": "Test."}}}""",
    )

    private val lessons = parseLessonCatalog(
        """{"version": 1, "groups": [{"id": "g", "name": "G"}], "lessons": [${lesson("a")}, ${lesson("b")}]}""",
    )

    private fun lesson(id: String) = """
        {"id": "$id", "group": "g", "name": "$id", "otherNames": [], "idea": "", "paragraphs": [], "mistake": "",
        "positions": [{"fen": "8/8/8/8/8/2k5/8/K2Q4 w - - 0 1", "goal": "win", "title": "", "hint": ""}],
        "line": [], "marks": []}
    """

    private val file = """
        {
          "version": 1,
          "shortLessons": [{
            "id": "plan", "subcategories": {"Pawn": ["One"], "Rook": ["One"]}, "goal": "Win it.",
            "plan": ["First.", "Then."], "mistake": "The typical mistake is to run.",
            "example": {
              "fen": "8/2k5/K7/P7/8/8/8/8 b - - 0 1", "goal": "draw",
              "line": [{"move": "Kb8", "note": "In time."}, {"move": "Kb6", "note": ""}],
              "marks": [{"from": 0, "to": 0, "squares": "a8"}, {"from": 2, "to": 2, "arrows": ["b6 a6"]}]
            },
            "classicLessons": {"lessons": ["b"], "note": "Read on."}
          }],
          "classicLessons": [{"subcategories": {"Pawn": ["Two"]}, "lessons": ["b", "a"], "note": "Both help."}]
        }
    """.trimIndent()

    private val checklist = file.replace(
        """"plan": ["First.", "Then."]""",
        """"questions": [{"question": "Who?", "text": "You.", "lessons": ["a", "b"]}]""",
    )

    private fun parse(file: String) = parseApproachCatalog(file, positions, lessons)

    @Test
    fun readsTheFile() {
        val catalog = parse(file)
        val lesson = assertIs<Approach.ShortLesson>(catalog[PositionId(0, 0, index = 5).subcategoryId])
        assertEquals("Win it.", lesson.goal)
        assertEquals("The typical mistake is to run.", lesson.mistake)
        assertEquals(listOf("First.", "Then.").map { ApproachStep(null, it, emptyList()) }, lesson.steps)
        assertEquals(LessonLinks(listOfNotNull(lessons["b"]), "Read on."), lesson.classicLessons)

        val example = lesson.example
        assertEquals(Goal.DRAW, example.goal)
        assertEquals("8/2k5/K7/P7/8/8/8/8 b - - 0 1", example.start.fen)
        assertEquals("[a8]", example.startMarks?.squares.toString())
        assertEquals(listOf("Kb8" to "In time.", "Kb6" to null), example.line.map { it.played.san to it.note })
        assertNull(example.line.first().marks)
        assertEquals("[[b6, a6]]", example.line.last().marks?.arrows.toString())

        // The same text for the other category.
        assertEquals<Approach?>(lesson, catalog[SubcategoryId(1, 0)])
        val links = LessonLinks(listOfNotNull(lessons["b"], lessons["a"]), "Both help.")
        assertEquals<Approach?>(Approach.ClassicLessons(links), catalog[SubcategoryId(0, 1)])
    }

    @Test
    fun readsAChecklist() {
        val lesson = assertIs<Approach.ShortLesson>(parse(checklist)[SubcategoryId(0, 0)])
        assertEquals(listOf(ApproachStep("Who?", "You.", listOfNotNull(lessons["a"], lessons["b"]))), lesson.steps)
    }

    @Test
    fun aSubcategoryCanHaveNothing() {
        assertNull(parse("""{"version": 1, "shortLessons": [], "classicLessons": []}""")[SubcategoryId(0, 0)])
    }

    private fun refuses(old: String, new: String, reason: String, file: String = this.file) {
        assertContains(file, old)
        val error = assertFailsWith<ApproachCatalogException>("$old -> $new") { parse(file.replaceFirst(old, new)) }
        assertContains(error.message.orEmpty(), reason)
    }

    @Test
    fun refusesNamesThatDoNotExist() {
        refuses("""{"Pawn": ["Two"]}""", """{"Pawn": ["Three"]}""", reason = "no subcategory Three in Pawn")
        refuses("""{"Pawn": ["Two"]}""", """{"Queen": ["Two"]}""", reason = "no subcategory Two in Queen")
        // Every category has subcategories of its own.
        refuses("""{"Pawn": ["Two"]}""", """{"Rook": ["Two"]}""", reason = "no subcategory Two in Rook")
        // All of its positions are hidden, so the player would never see it.
        refuses("""{"Pawn": ["Two"]}""", """{"Pawn": ["None"]}""", reason = "no subcategory None in Pawn")
        refuses("""["b", "a"]""", """["b", "c"]""", reason = "no lesson c in")
        refuses("""{"lessons": ["b"]""", """{"lessons": ["c"]""", reason = "no lesson c in plan")
        refuses("""["a", "b"]""", """["a", "c"]""", reason = "no lesson c in plan", file = checklist)
    }

    @Test
    fun refusesTwoAnswersToTheSameQuestion() {
        refuses("""{"Pawn": ["Two"]}""", """{"Pawn": ["One"]}""", reason = "more than one approach to One")
        refuses(""""Rook": ["One"]""", """"Rook": ["One", "One"]""", reason = "more than one approach to One")
        val lesson = file.substringAfter("\"shortLessons\": [").substringBefore("],\n  \"classicLessons\"")
        val other = lesson.replace("""{"Pawn": ["One"], "Rook": ["One"]}""", """{"Pawn": ["Two"]}""")
        refuses(lesson, "$lesson, $other", reason = "a short lesson twice")
        refuses("""["b", "a"]""", """["b", "b"]""", reason = "one twice")
    }

    @Test
    fun refusesWhatIsEmptyOrIncomplete() {
        refuses("""{"Pawn": ["Two"]}""", "{}", reason = "an approach to nothing")
        refuses("""{"Pawn": ["Two"]}""", """{"Pawn": []}""", reason = "no subcategories of Pawn")
        refuses("""["b", "a"]""", "[]", reason = "no lessons")
        refuses(""""plan": ["First.", "Then."],""", "", reason = "either a plan or questions")
        refuses(""""plan":""", """"questions": [], "plan":""", reason = "either a plan or questions")
        refuses("""["First.", "Then."]""", "[]", reason = "no steps in plan")
        refuses("\"Both help.\"", "\" \"", reason = "an empty note")
        refuses("\"Read on.\"", "\"\"", reason = "an empty note in plan")
        for (field in listOf("goal", "mistake", "example", "marks", "note", "lessons")) {
            refuses("\"$field\"", "\"${field}s\"", reason = "${field}s")
        }
        refuses("\"version\": 1", "\"version\": 2", reason = "version 2")
        refuses("{", "", reason = "")
    }

    /** The reader is the one for the classic lessons, whose tests have every mistake. */
    @Test
    fun refusesExamplesWithMistakes() {
        refuses("\"Kb8\"", "\"Kb7\"", reason = "no move Kb7 in plan")
        refuses("8/2k5/K7/P7", "8/2k5/K7/P8", reason = "in plan")
        refuses("\"a8\"", "\"a9\"", reason = "no square a9 in the marks from 0 in plan")
        refuses(""""from": 2, "to": 2""", """"from": 2, "to": 3""", reason = "marks from 2 to 3 in plan")
        refuses("\"goal\": \"draw\"", "\"goal\": \"checkmate\"", reason = "checkmate")
    }

    // endregion
}
