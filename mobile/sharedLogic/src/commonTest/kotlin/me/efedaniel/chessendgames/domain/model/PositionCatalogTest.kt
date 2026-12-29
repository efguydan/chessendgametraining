package me.efedaniel.chessendgames.domain.model

import me.efedaniel.chessendgames.data.local.PositionCatalogException
import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.testutil.bundledCatalog
import me.efedaniel.chessendgames.testutil.bundledLessons
import me.efedaniel.chessendgames.testutil.composersFile
import me.efedaniel.chessendgames.testutil.correctionsFile
import me.efedaniel.chessendgames.testutil.positionsFile
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PositionCatalogTest {
    @Test
    fun everyBundledPositionIsPlayable() {
        assertEquals(3458, bundledCatalog.count)
        assertEquals(List(10) { 1000 }, bundledCatalog.matePuzzles.map { it.size })

        val endgames = bundledCatalog.categories.flatMap { it.subcategories }.flatMap { it.games }.map { it.fen }
        val broken = (endgames + bundledCatalog.matePuzzles.flatten()).mapNotNull { fen ->
            try {
                if (Game(fen).end() != null) "already over: $fen" else null
            } catch (error: FenException) {
                "${error.message}: $fen"
            }
        }
        assertTrue(broken.isEmpty(), "${broken.size} broken: ${broken.take(20).joinToString("\n")}")
    }

    @Test
    fun someBundledPositionsBeginAfterADoubleStep() {
        fun count(fens: List<String>) = fens.count { Board(it).doubleStep != null }
        assertEquals(2, count(bundledPositions.map { it.fen }))
        assertEquals(15, count(bundledCatalog.matePuzzles.flatten()))
        assertEquals(0, count(bundledLessons.lessons.flatMap { it.positions }.map { it.endgame.fen }))
        // The capture is legal in no other one, so no FEN here names a step that cannot have been.
        val named = (bundledPositions.map { it.fen } + bundledCatalog.matePuzzles.flatten()).map(::Board)
        assertEquals(2 + 15, named.count { it.enPassant != null })
    }

    @Test
    fun neighboursCrossCategories() {
        val first = PositionId(category = 0, subcategory = 0, index = 0)
        assertNull(bundledCatalog.positionBefore(first))
        var id = first
        repeat(199) {
            val next = bundledCatalog.positionAfter(id) ?: return@repeat
            assertEquals(id, bundledCatalog.positionBefore(next))
            id = next
        }
        assertEquals(1, id.category)
    }

    @Test
    fun aSubcategoryGoesOnWithItsFirstPositionThatIsNotSolved() {
        val id = SubcategoryId(category = 0, subcategory = 2)
        val games = bundledCatalog[id].games
        assertEquals("Two Rooks", bundledCatalog[id].name)
        fun next(solved: Iterable<Int>): PositionId {
            // A failed one is not solved.
            val attempts = games.associate { it.fen to Attempt.Failed } +
                solved.associate { games[it].fen to Attempt.Solved(9) }
            return bundledCatalog.positionToPlay(id, PlayerProgress(attempts = attempts))
        }
        assertEquals(PositionId(0, 2, 0), next(emptyList()))
        assertEquals(PositionId(0, 2, 1), next(listOf(0, 2, 3)))
        assertEquals(PositionId(0, 2, 4), next(0..3))
        // All are solved, so it begins again.
        assertEquals(PositionId(0, 2, 0), next(games.indices))
    }

    private val PositionCatalog.positions get() = categories.flatMap { it.subcategories }.flatMap { it.games }

    /** The bundled positions as they are in upstream's file. */
    private val upstreamCatalog by lazy {
        parsePositionCatalog(positionsFile("endgamedatabase.json"), "[]", composersFile(), NO_CORRECTIONS)
    }

    // region Corrections

    @Test
    fun theBundledPositionsAreCorrected() {
        // As for the composers, a position that is there twice would count only once.
        val lines = correctionsFile().lines().filter { "\"reason\"" in it }
        val upstream = upstreamCatalog.positions.associateBy { it.fen }
        val bundled = bundledPositions.associateBy { it.fen }
        assertEquals(3571, upstreamCatalog.count)
        assertEquals(upstreamCatalog.count, upstream.size)
        assertEquals(bundledCatalog.count, bundled.size)
        assertEquals(137, lines.size)
        assertEquals(113, lines.count { "\"hide\"" in it })
        assertEquals(113 + 2, (upstream.keys - bundled.keys).size)

        // Two that White can win only by taking en passant.
        assertEquals(
            mapOf(
                "8/8/p6p/PpkP3P/2Pp4/8/2K5/8 w - b6 0 1" to Composer("L. Prokeš", 1964),
                "6nk/2p4p/3B1P1P/5KpP/8/8/8/8 w - g6 0 1" to Composer("A. Troitzky", 1925),
            ),
            (bundled.keys - upstream.keys).associateWith { bundled[it]?.composer },
        )
        for (fen in bundled.keys - upstream.keys) {
            // The board keeps the square.
            assertEquals(fen, Board(fen).fen)
            assertEquals(Goal.CHECKMATE, bundled[fen]?.goal)
        }

        val changed = bundledPositions.filter { it.fen in upstream && it.goal != upstream[it.fen]?.goal }
        assertEquals(11, changed.size)
        assertEquals(setOf(Goal.CHECKMATE), changed.map { it.goal }.toSet())
        // Nothing else is different, but for the first moves.
        val expected = upstream + changed.associate { it.fen to upstream.getValue(it.fen).copy(goal = Goal.CHECKMATE) }
        for (position in bundledPositions.filter { it.fen in upstream }) {
            assertEquals(expected[position.fen], position.copy(firstMove = null))
        }
        // The other studies ended in a draw, so they are not these positions.
        assertEquals(listOf("V. Evreinov", "H. Rinck", "A. Wotawa"), changed.mapNotNull { it.composer?.name })
    }

    @Test
    fun someBundledPositionsHaveAFirstMove() {
        val moves = bundledPositions.mapNotNull { position -> position.firstMove?.let { position.fen to it.uci } }.toMap()
        assertEquals(12, moves.size)
        assertEquals("h5h6", moves["8/2p3p1/5pp1/P1kP3P/8/5K2/P7/8 w - - 0 1"])
        // The tablebase knows the moves of smaller positions.
        assertTrue(moves.keys.all { Board(it).pieceCount > 7 })
    }

    /** Three positions, two of them alone in their subcategory. */
    private val three = """{"categories": [{"name": "Basic", "subcategories": [
        {"name": "Queen", "games": [{"fen": "a", "target": "checkmate", "mateIn": 9}]},
        {"name": "Rook", "games": [{"fen": "b", "target": "draw"}]},
        {"name": "Pawn", "games": [{"fen": "c", "target": "checkmate", "mateIn": 3}, {"fen": "d", "target": "draw"}]}
    ]}]}"""

    private fun corrected(corrections: String, composers: String = ""): PositionCatalog = parsePositionCatalog(
        three, "[]", """{"version": 1, "composers": {$composers}}""", """{"version": 1, "corrections": {$corrections}}""",
    )

    @Test
    fun hiddenPositionsAreNowhere() {
        val catalog = corrected(""""c": {"hide": true, "reason": "lost"}""")
        assertEquals(listOf("a", "b", "d"), catalog.positions.map { it.fen })
        assertEquals(3, catalog.count)
        val before = PositionId(category = 0, subcategory = 1, index = 0)
        val after = PositionId(category = 0, subcategory = 2, index = 0)
        assertEquals(after, catalog.positionAfter(before))
        assertEquals(before, catalog.positionBefore(after))
        assertNull(catalog.positionAfter(after))
    }

    @Test
    fun anEmptySubcategoryIsNotThere() {
        val catalog = corrected(""""a": {"hide": true, "reason": "lost"}""")
        assertEquals(listOf("Rook", "Pawn"), catalog.categories.single().subcategories.map { it.name })
        assertEquals("b", catalog[PositionId(0, 0, 0)].fen)
        repeat(50) { assertNotNull(catalog.randomPosition()) }
    }

    @Test
    fun correctsTheGoal() {
        val catalog = corrected(
            corrections = """
                "a": {"goal": "draw", "reason": "drawn"}, "b": {"goal": "win", "mateIn": 4, "reason": "won"}
            """,
            composers = """"c": {"name": "R. Réti", "year": 1921}""",
        )
        assertEquals(
            listOf(
                EndgamePosition("a", Goal.DRAW, mateIn = null),
                EndgamePosition("b", Goal.CHECKMATE, mateIn = 4),
                EndgamePosition("c", Goal.CHECKMATE, mateIn = 3, Composer("R. Réti", 1921)),
                EndgamePosition("d", Goal.DRAW, mateIn = null),
            ),
            catalog.positions,
        )
    }

    /** One position, which is to be won in nine moves. */
    private fun withFirstMove(correction: String): EndgamePosition = parsePositionCatalog(
        """{"categories": [{"name": "Basic", "subcategories": [
            {"name": "Queen", "games": [{"fen": "$fen", "target": "checkmate", "mateIn": 9}]}
        ]}]}""",
        "[]", NOBODY, """{"version": 1, "corrections": {"$fen": {$correction, "reason": "too hard"}}}""",
    )[PositionId(0, 0, 0)]

    @Test
    fun aFirstMoveChangesNothingElse() {
        val move = Move.of("c1d1")
        val position = withFirstMove(""""firstMove": "Qd1"""")
        assertEquals(EndgamePosition(fen, Goal.CHECKMATE, mateIn = 9, firstMove = move), position)
        assertEquals(Challenge(fen, Goal.CHECKMATE, mateIn = 9, moveLimit = null, firstMove = move), Challenge(position))
        assertEquals(
            EndgamePosition(fen, Goal.DRAW, mateIn = null, firstMove = move),
            withFirstMove(""""goal": "draw", "firstMove": "Qd1""""),
        )
    }

    @Test
    fun refusesAFirstMoveWithMistakes() {
        fun refuses(correction: String, reason: String) {
            val error = assertFailsWith<PositionCatalogException>(correction) { withFirstMove(correction) }
            assertContains(error.message.orEmpty(), reason)
        }
        // Not possible, and not written as the app writes it.
        for (move in listOf("Qa8", "Qd1+", "c1d1", "")) refuses(""""firstMove": "$move"""", reason = "no move $move in")
        refuses(""""hide": true, "firstMove": "Qd1"""", reason = "a first move for")
        refuses(""""firstMove": "Qd1", "mateIn": 8""", reason = "moves to mate for")
    }

    /** A black pawn has just gone past a white one, from c7 to c5. */
    private val pawns = "4k3/8/8/2pP4/8/8/8/4K3 w - - 0 1"

    private fun withFen(new: String, original: String = pawns): EndgamePosition = parsePositionCatalog(
        """{"categories": [{"name": "Pawn", "subcategories": [
            {"name": "Pawn", "games": [{"fen": "$original", "target": "checkmate", "mateIn": 9}]}
        ]}]}""",
        "[]",
        """{"version": 1, "composers": {"$original": {"name": "R. Réti", "year": 1921}}}""",
        """{"version": 1, "corrections": {"$original": {"fen": "$new", "reason": "incomplete"}}}""",
    )[PositionId(0, 0, 0)]

    @Test
    fun addsAnEnPassantSquare() {
        val new = pawns.replace("- 0", "c6 0")
        assertEquals(EndgamePosition(new, Goal.CHECKMATE, mateIn = null, Composer("R. Réti", 1921)), withFen(new))

        val black = "4k3/8/8/8/2pP4/8/8/4K3 b - - 0 1"
        assertEquals(black.replace("- 0", "d3 0"), withFen(black.replace("- 0", "d3 0"), black).fen)
    }

    @Test
    fun refusesAnImpossibleEnPassantSquare() {
        fun refuses(new: String, original: String = pawns, reason: String = "no pawn can have made the step") {
            val error = assertFailsWith<PositionCatalogException>(new) { withFen(new, original) }
            assertContains(error.message.orEmpty(), reason)
        }
        fun refusesSquare(square: String, original: String) = refuses(original.replace("- 0", "$square 0"), original)
        refuses(pawns)
        for (square in listOf("d6", "c5", "c3", "x")) refusesSquare(square, pawns)
        // White takes en passant only on the sixth rank.
        refusesSquare("c3", "4k3/8/8/8/8/8/2pP4/4K3 w - - 0 1")
        // Something stands where the pawn came from or what it came past, or no pawn is there.
        refusesSquare("c6", pawns.replace("4k3/8", "4k3/2n5"))
        refusesSquare("c6", pawns.replace("4k3/8/8", "4k3/8/2n5"))
        refusesSquare("c6", pawns.replace("2pP4", "2nP4"))
        // Before the step, the pawn on g7 would have given check with Black to move, or the bishop on a7.
        refusesSquare("g6", "8/8/4k2K/6pP/5Pp1/8/8/8 w - - 0 1")
        refusesSquare("c6", "4k3/b7/8/2pP4/8/4K3/8/8 w - - 0 1")
        // Nothing else may change.
        val more = "more than an en passant square"
        refuses("4k3/8/8/2pP4/8/8/8/3K4 w - c6 0 1", reason = more)
        refuses("4k3/8/8/2pP4/8/8/8/4K3 b - c6 0 1", reason = more)
        refuses("4k3/8/8/2pP4/8/8/8/4K3 w - c6 5 1", reason = more)
        refuses("", reason = more)
    }

    @Test
    fun refusesCorrectionsWithMistakes() {
        fun refuses(corrections: String, reason: String) {
            val error = assertFailsWith<PositionCatalogException>(corrections) { corrected(corrections) }
            assertContains(error.message.orEmpty(), reason)
        }
        refuses(""""e": {"hide": true, "reason": "lost"}""", reason = "corrections of positions that are not in the")
        refuses(""""a": {"hide": true}""", reason = "reason")
        refuses(""""a": {"hide": true, "reason": " "}""", reason = "no reason to correct a")
        refuses(""""a": {"reason": "lost"}""", reason = "not one correction for a")
        refuses(""""a": {"hide": false, "reason": "lost"}""", reason = "not one correction for a")
        refuses(""""a": {"hide": true, "goal": "draw", "reason": "drawn"}""", reason = "not one correction for a")
        refuses(""""a": {"goal": "draw", "fen": "b", "reason": "drawn"}""", reason = "not one correction for a")
        refuses(""""a": {"hide": true, "mateIn": 3, "reason": "lost"}""", reason = "moves to mate for a")
        refuses(""""a": {"goal": "win", "reason": "won"}""", reason = "the same goal for a")
        refuses(""""a": {"goal": "checkmate", "reason": "won"}""", reason = "checkmate")
        refuses(""""a": {"Hide": true, "reason": "lost"}""", reason = "Hide")
    }

    // endregion

    // region Composers

    private val bundledPositions = bundledCatalog.positions

    @Test
    fun theBundledPositionsNameTheirComposers() {
        // The file has a line for each position. A position that is there twice would count only once.
        val lines = composersFile().lines().count { "\"name\"" in it }
        val upstream = upstreamCatalog.positions.mapNotNull { it.composer }
        assertEquals(lines, upstream.size)
        assertEquals(2079, upstream.size)
        assertEquals(2009, upstream.count { it.year != null })
        // The others are hidden.
        assertEquals(1980, bundledPositions.count { it.composer != null })

        fun composer(fen: String) = bundledPositions.single { it.fen == fen }.composer
        assertEquals(Composer("F. Saavedra and G. Barbier", 1895), composer("8/8/1KP5/3r4/8/8/8/k7 w - - 0 1"))
        // From the time after his death.
        assertEquals(Composer("J. Vančura", year = null), composer("4K1k1/R5P1/8/8/8/2b5/8/8 w - - 0 1"))
        // Not in the collection, theory, and not the first to compose it.
        for (fen in listOf(
            "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", "1rk5/8/1P6/1K6/8/8/8/1R6 w - - 0 1", "4n3/8/4k3/PP6/K7/8/8/8 w - - 0 1",
        )) assertNull(composer(fen))
    }

    @Test
    fun composersAreWrittenAlike() {
        val composers = bundledPositions.mapNotNull { it.composer }
        val person = Regex("""((\p{L}\.)+|E[dm]\.) (de |van |van den |van der |von )?\p{Lu}[\p{L}' -]+""")
        val odd = composers.map { it.name }.distinct().filterNot { name ->
            val parts = name.removeSuffix(" and others").split(" and ")
            // The first of "V. and M. Platov" has only an initial.
            name == "Pfeiffer" || person.matches(parts.last()) &&
                parts.dropLast(1).all { person.matches(it) || person.matches("$it Platov") }
        }
        assertEquals(emptyList(), odd)
        assertEquals(emptyList(), composers.filter { it.year != null && it.year !in 1850..2026 })
    }

    // endregion

    // region Files with mistakes

    private val fen = "8/8/3k4/8/8/3K4/8/2Q5 w - - 0 1"
    private val endgames = """{"categories": [{"name": "Basic", "subcategories": [
        {"name": "Queen", "games": [{"fen": "$fen", "target": "checkmate", "new": 1}]}
    ]}]}"""

    private fun composer(composers: String): Composer? =
        parsePositionCatalog(endgames, "[]", """{"version": 1, "composers": {$composers}}""", NO_CORRECTIONS)
            .get(PositionId(0, 0, 0)).composer

    @Test
    fun readsComposers() {
        assertNull(composer(""))
        assertEquals(Composer("A. Troitzky", 1906), composer(""""$fen": {"name": "A. Troitzky", "year": 1906}"""))
        assertEquals(Composer("A. Troitzky", year = null), composer(""""$fen": {"name": "A. Troitzky"}"""))
    }

    @Test
    fun refusesUnreadableFiles() {
        fun refuses(
            endgames: String = this.endgames, puzzles: String = "[]", composers: String = NOBODY,
            corrections: String = NO_CORRECTIONS,
        ) = assertFailsWith<PositionCatalogException> {
            parsePositionCatalog(endgames, puzzles, composers, corrections)
        }.message.orEmpty()
        refuses(endgames = """{"categories": 1}""")
        refuses(puzzles = "[")

        refuses(composers = "")
        refuses(composers = NOBODY.dropLast(1))
        refuses(composers = """{"version": 1}""")
        assertContains(refuses(composers = NOBODY.replace("1", "2")), "composers of version 2")

        refuses(corrections = "")
        refuses(corrections = """{"version": 1}""")
        assertContains(refuses(corrections = NO_CORRECTIONS.replace("1", "2")), "corrections of version 2")
    }

    @Test
    fun refusesComposersWithMistakes() {
        fun refuses(composers: String, reason: String) {
            val error = assertFailsWith<PositionCatalogException>(composers) { composer(composers) }
            assertContains(error.message.orEmpty(), reason)
        }
        val other = fen.replace("Q", "R")
        refuses(""""$other": {"name": "A. Troitzky"}""", reason = other)
        refuses(""""$fen": {"year": 1906}""", reason = "name")
        refuses(""""$fen": "A. Troitzky"""", reason = "")
        for (name in listOf("", " ", "A. Troitzky ")) refuses(""""$fen": {"name": "$name"}""", reason = fen)
        for (year in listOf("0", "190", "19066")) {
            refuses(""""$fen": {"name": "A. Troitzky", "year": $year}""", reason = "no year $year for $fen")
        }
        refuses(""""$fen": {"name": "A. Troitzky", "Year": 1906}""", reason = "Year")
    }

    // endregion

    private companion object {
        const val NOBODY = """{"version": 1, "composers": {}}"""
        const val NO_CORRECTIONS = """{"version": 1, "corrections": {}}"""
    }
}
