package me.efedaniel.chessendgames.domain.model

import me.efedaniel.chessendgames.data.local.PositionCatalogException
import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.testutil.bundledCatalog
import kotlin.test.Test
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

    @Test
    fun refusesUnreadableFiles() {
        assertFailsWith<PositionCatalogException> { parsePositionCatalog("""{"categories": 1}""", "[]") }
        assertFailsWith<PositionCatalogException> { parsePositionCatalog("""{"categories": []}""", "[") }
    }
}
