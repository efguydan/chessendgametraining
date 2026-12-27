package me.efedaniel.chessendgames.domain.model

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class RulesTest {
    private fun perft(board: Board, depth: Int): Int {
        val moves = board.legalMoves()
        if (depth == 1) return moves.size
        return moves.sumOf { perft(board.playing(it)!!, depth - 1) }
    }

    private fun play(fen: String, vararg moves: String): Game = moves.fold(Game(fen)) { game, text ->
        assertNotNull(game.playing(assertNotNull(Move.of(text))), "$text should be legal")
    }

    /** Published move counts from https://www.chessprogramming.org/Perft_Results */
    private fun checkMoveCount(fen: String, depth: Int, expected: Int) {
        assertEquals(expected, perft(Board(fen), depth))
    }

    @Test
    fun moveCountsFromTheStart() =
        checkMoveCount("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1", 3, 8902)

    @Test
    fun moveCountsWithCastling() =
        checkMoveCount("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 3, 97862)

    @Test
    fun moveCountsWithEnPassant() = checkMoveCount("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 4, 43238)

    @Test
    fun moveCountsInCheck() =
        checkMoveCount("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 3, 9467)

    @Test
    fun moveCountsWithPromotion() =
        checkMoveCount("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 3, 62379)

    @Test
    fun fenRoundTrip() {
        val fen = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 4 17"
        assertEquals(fen, Board(fen).fen)
    }

    @Test
    fun rejectsBadFen() {
        for (fen in listOf("8/3k4/8/8/8/8/2K5 w - - 0 1", "8/3k4/8/8/8/8/2K5/2Q6 w - - 0 1")) {
            assertFailsWith<FenException.Malformed>(fen) { Board(fen) }
        }
        val illegal = listOf(
            "8/8/8/8/8/8/2K5/2Q5 w - - 0 1",
            "3k4/8/8/8/8/8/2K5/3Q4 w - - 0 1",
            "3k3P/8/8/8/8/8/2K5/8 w - - 0 1",
        )
        for (fen in illegal) assertFailsWith<FenException.IllegalPosition>(fen) { Board(fen) }
    }

    @Test
    fun enPassantRemovesPawnAndResetsClock() {
        val game = play("4k3/8/8/8/3p4/8/4P3/4K3 w - - 7 1", "e2e4", "d4e3")
        assertEquals("4k3/8/8/8/8/4p3/8/4K3 w - - 0 2", game.board.fen)
        assertEquals("dxe3", game.history[1].san)
    }

    @Test
    fun enPassantSquareOnlyKeptWhenUsable() {
        assertNull(play("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", "e2e4").board.enPassant)
        assertEquals(Square.of("e3"), play("4k3/8/8/8/3p4/8/4P3/4K3 w - - 0 1", "e2e4").board.enPassant)
    }

    @Test
    fun notation() {
        assertEquals("Rae1", play("6k1/8/8/8/8/8/1K6/R6R w - - 0 1", "a1e1").history[0].san)
        assertEquals("e8=N+", play("8/4P1k1/8/8/8/8/8/4K3 w - - 0 1", "e7e8n").history[0].san)
        assertEquals("Ra8#", play("6k1/5ppp/8/8/8/8/8/R3K3 w Q - 0 1", "a1a8").history[0].san)
        assertEquals("O-O-O", play("6k1/5ppp/8/8/8/8/8/R3K3 w Q - 0 1", "e1c1").history[0].san)
    }

    @Test
    fun readsItsOwnNotation() {
        val fens = listOf(
            "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1",
            "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8",
        )
        for (board in fens.map(::Board)) {
            assertEquals(board.legalMoves(), board.legalMoves().map { board.move(assertNotNull(board.san(it))) })
        }
        assertNull(Board("6k1/8/8/8/8/8/1K6/R6R w - - 0 1").move("Re1"))
    }

    @Test
    fun endings() {
        assertEquals(GameEnd.CHECKMATE, play("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1", "a1a8").end())
        assertEquals(GameEnd.STALEMATE, play("k7/8/1K6/8/8/8/8/2Q5 w - - 0 1", "c1c7").end())
        assertEquals(GameEnd.STALEMATE, play("8/8/8/8/3k4/8/3p4/3K4 b - - 0 1", "d4d3").end())
        assertNull(play("8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", "c1d1").end())
        assertEquals(GameEnd.FIFTY_MOVES, play("8/8/8/8/8/2k5/8/K2Q4 w - - 99 80", "d1e1").end())
        assertEquals(GameEnd.INSUFFICIENT_MATERIAL, Game("8/3k4/8/8/8/8/2K5/2B5 w - - 0 1").end())
    }

    @Test
    fun threefoldRepetitionCanBeIgnored() {
        val game = play(
            "8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1",
            "c1d1", "d7e7", "d1c1", "e7d7", "c1d1", "d7e7", "d1c1", "e7d7",
        )
        assertEquals(GameEnd.THREEFOLD_REPETITION, game.end())
        assertNull(game.end(countsRepetition = false))
    }

    @Test
    fun pgnStartsFromPosition() {
        val game = play("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1", "a1a8")
        assertTrue("[FEN \"6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1\"]" in game.pgn)
        assertTrue(game.pgn.endsWith("1. Ra8# 1-0"))
    }

    @Test
    fun equalPositionsAreEqualHoweverTheyWereReached() {
        val played = play("8/3k4/8/8/8/8/2K5/2Q5 w - - 0 1", "c1d1").board
        assertEquals(Board(played.fen), played)
        assertEquals(Board(played.fen).hashCode(), played.hashCode())
    }
}
