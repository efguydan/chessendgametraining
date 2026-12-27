package me.efedaniel.chessendgames.domain.model

import me.efedaniel.chessendgames.data.local.PositionCatalogException
import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.testutil.bundledCatalog
import me.efedaniel.chessendgames.testutil.composersFile
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PositionCatalogTest {
    @Test
    fun everyBundledPositionIsPlayable() {
        assertEquals(3571, bundledCatalog.count)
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

    // region Composers

    private val bundledPositions = bundledCatalog.categories.flatMap { it.subcategories }.flatMap { it.games }

    @Test
    fun theBundledPositionsNameTheirComposers() {
        // The file has a line for each position. A position that is there twice would count only once.
        val lines = composersFile().lines().count { "\"name\"" in it }
        val composed = bundledPositions.mapNotNull { it.composer }
        assertEquals(lines, composed.size)
        assertEquals(2084, composed.size)
        assertEquals(2013, composed.count { it.year != null })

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
        parsePositionCatalog(endgames, "[]", """{"version": 1, "composers": {$composers}}""")
            .get(PositionId(0, 0, 0)).composer

    @Test
    fun readsComposers() {
        assertNull(composer(""))
        assertEquals(Composer("A. Troitzky", 1906), composer(""""$fen": {"name": "A. Troitzky", "year": 1906}"""))
        assertEquals(Composer("A. Troitzky", year = null), composer(""""$fen": {"name": "A. Troitzky"}"""))
    }

    @Test
    fun refusesUnreadableFiles() {
        fun refuses(endgames: String = this.endgames, puzzles: String = "[]", composers: String = NOBODY) =
            assertFailsWith<PositionCatalogException> { parsePositionCatalog(endgames, puzzles, composers) }
                .message.orEmpty()
        refuses(endgames = """{"categories": 1}""")
        refuses(puzzles = "[")

        refuses(composers = "")
        refuses(composers = NOBODY.dropLast(1))
        refuses(composers = """{"version": 1}""")
        assertContains(refuses(composers = NOBODY.replace("1", "2")), "version 2")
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
    }
}
