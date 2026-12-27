package me.efedaniel.chessendgames.domain.model

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class MoveTreeTest {
    private fun tree(vararg moves: String) = MoveTree(Board("7k/8/5K2/8/8/8/8/6Q1 w - - 0 1")).also { it.play(*moves) }

    private fun MoveTree.play(vararg moves: String) = moves.forEach { assertNotNull(play(Move.of(it)!!)) }

    private val MoveTree.sans get() = line.map { it.played.san }

    @Test
    fun steppingForwardRetracesTheLastLine() {
        val tree = tree("f6f7", "h8h7")
        tree.goTo(null)
        tree.play("g1a1", "h8g8")
        tree.goTo(null)
        tree.goToEnd()
        assertEquals(listOf("Qa1", "Kg8"), tree.sans)
    }

    @Test
    fun replayingAMoveDoesNotDuplicateIt() {
        val tree = tree("f6f7")
        tree.stepBack()
        tree.play("f6f7")
        assertEquals(1, tree.alternativesTo(tree.current!!).size)
    }

    @Test
    fun removingAMoveStepsBackOutOfIt() {
        val tree = tree("f6f7", "h8h7", "g1g3")
        tree.remove(tree.line[1].id)
        assertEquals(listOf("Kf7"), tree.sans)
        assertEquals(tree.line[0].id, tree.current)
        tree.remove(tree.line[0].id)
        assertTrue(tree.isEmpty)
        assertNull(tree.current)
        assertFalse(tree.canStepForward)
    }

    @Test
    fun anAgreedDrawEndsOnlyItsOwnPosition() {
        val tree = tree("f6f7", "h8h7")
        assertTrue(tree.game.pgn.endsWith("1. Kf7 Kh7 *"))
        tree.agreeToDraw()
        assertEquals(GameEnd.AGREEMENT, tree.game.end())
        assertTrue(tree.game.pgn.endsWith("1. Kf7 Kh7 1/2-1/2"))

        tree.stepBack()
        assertNull(tree.game.end())
        assertTrue(tree.game.pgn.endsWith("1. Kf7 *"))
        tree.stepForward()
        assertEquals(GameEnd.AGREEMENT, tree.game.end())

        // Playing on from before takes the agreement back.
        tree.stepBack()
        tree.play("h8h7")
        assertNull(tree.game.end())
    }
}
