package me.efedaniel.chessendgames.domain.model

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

class PremoveTest {
    private fun square(name: String) = assertNotNull(Square.of(name))

    private fun move(uci: String) = assertNotNull(Move.of(uci))

    /** Where the piece on [from] can premove, in alphabetical order. */
    private fun targets(fen: String, from: String): String =
        Board(fen).premoves(square(from)).map { it.uci.drop(2) }.sorted().joinToString(" ")

    /** White's queue after these moves on [fen], where Black is to move. */
    private fun queue(fen: String, vararg moves: String): List<Premove> =
        moves.foldIndexed(emptyList()) { id, queue, uci ->
            assertNotNull(PremovePlan(Board(fen), Side.WHITE, queue).adding(move(uci), id), "$uci should be possible")
        }

    private fun List<Premove>.ucis() = map { it.move.uci }

    // region What a piece can do

    @Test
    fun nothingInTheWayBlocksAPremove() {
        // A pawn of each side stands on the rook's lines, and the king next to it.
        val fen = "4k3/8/8/p7/8/P7/8/RK6 b - - 0 1"
        assertEquals("a2 a3 a4 a5 a6 a7 a8 c1 d1 e1 f1 g1 h1", targets(fen, "a1"))
        assertEquals("e4 e6 f3 f7 h3 h7", targets("4k3/8/8/6N1/8/8/8/4K3 b - - 0 1", "g5"))
        assertEquals(27, Board("4k3/8/8/8/3Q4/8/8/4K3 b - - 0 1").premoves(square("d4")).size)
        assertEquals(13, Board("4k3/8/8/8/3B4/8/8/4K3 b - - 0 1").premoves(square("d4")).size)
    }

    @Test
    fun aPieceCanGoWhereItsOwnSideStandsToRecapture() {
        val fen = "4k3/8/8/8/5P2/6K1/8/3R4 b - - 0 1"
        assertTrue("f4" in targets(fen, "g3").split(" "))
        // But the king is never captured, so nothing is recaptured on its square.
        assertEquals("a1 b1 d2 d3 d4 d5 d6 d7 d8 e1 f1 g1 h1", targets("4k3/8/8/8/8/8/8/2KR4 b - - 0 1", "d1"))
    }

    @Test
    fun aKingCanPremoveIntoWhatIsCheckNow() {
        assertEquals("d1 d2 e2 f1 f2", targets("4k3/3r4/8/8/8/8/8/4K3 b - - 0 1", "e1"))
    }

    @Test
    fun aPawnCanAdvanceAndCaptureWhateverIsThere() {
        assertEquals("d3 e3 e4 f3", targets("4k3/8/8/8/8/4p3/4P3/4K3 b - - 0 1", "e2"))
        assertEquals("a5 b5", targets("4k3/8/8/8/P7/8/8/4K3 b - - 0 1", "a4"))
        assertEquals("d5 e5 f5", targets("4k3/8/8/8/4P3/8/8/4K3 b - - 0 1", "e4"))
        assertEquals("d6 e5 e6 f6", targets("4k3/4p3/8/8/8/8/8/4K3 w - - 0 1", "e7"))
    }

    @Test
    fun aPawnOnTheLastRankBecomesAnything() {
        assertEquals("a8b a8n a8q a8r b8b b8n b8q b8r", targets("4k3/P7/8/8/8/8/8/4K3 b - - 0 1", "a7"))
    }

    @Test
    fun castlingNeedsOnlyTheRight() {
        val ordinary = "d1 d2 e2 f1 f2"
        // Through pieces and an attacked square: all of that may have changed.
        assertEquals("c1 $ordinary g1", targets("4k3/8/8/8/5r2/8/8/RN2K1NR b KQ - 0 1", "e1"))
        assertEquals("$ordinary g1", targets("4k3/8/8/8/8/8/8/R3K2R b K - 0 1", "e1"))
        assertEquals(ordinary, targets("4k3/8/8/8/8/8/8/R3K2R b - - 0 1", "e1"))
        assertEquals("c8 d7 d8 e7 f7 f8 g8", targets("r3k2r/8/8/8/8/8/8/4K3 w kq - 0 1", "e8"))
        // The FEN claims a right that has no rook to go with it.
        assertEquals(ordinary, targets("4k3/8/8/8/8/8/8/4K3 b KQ - 0 1", "e1"))
    }

    @Test
    fun anEmptySquareHasNoPremoves() {
        assertTrue(Board("4k3/8/8/8/8/8/8/4K3 b - - 0 1").premoves(square("a1")).isEmpty())
    }

    /** A premove is a promise, so it must never leave out what will be legal after some reply. */
    @Test
    fun everyLegalAnswerCouldHaveBeenAPremove() {
        val fens = listOf(
            "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R b KQkq - 0 1",
            "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 b - - 0 1",
            "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R b KQ - 1 8",
        )
        for (board in fens.map(::Board)) {
            for (reply in board.legalMoves()) {
                for (answer in assertNotNull(board.playing(reply)).legalMoves()) {
                    assertTrue(answer in board.premoves(answer.from), "$answer after $reply on $board")
                }
            }
        }
    }

    // endregion

    // region Queues

    private val rookEnding = "5r2/8/2k5/8/5P2/6K1/8/3R4 b - - 0 1"

    @Test
    fun laterPremovesBuildOnEarlierOnes() {
        val queue = queue(rookEnding, "g3f3", "f3g4", "d1d5", "g4h5")
        assertEquals(listOf("Kf3", "Kg4", "Rd5", "Kh5"), queue.map { it.san })
        assertEquals(listOf(0, 1, 2, 3), queue.map { it.id })
        assertEquals(Piece(PieceKind.KING, Side.WHITE), queue.last().piece)
        val moves = PremovePlan(Board(rookEnding), Side.WHITE, queue).moves
        assertTrue(move("h5h6") in moves, "from where the plan leaves the king")
        assertTrue(move("g3g2") in moves, "from where the king really stands")
        assertTrue(moves.none { it.from == square("f3") || it.from == square("g4") }, "the king only passes there")
        assertTrue(moves.none { it.from == square("f8") }, "not the opponent's rook")
    }

    @Test
    fun movingTheRealPieceAgainReplacesItsPlan() {
        val queue = queue(rookEnding, "d1d5", "g3f3", "f3g4", "d5a5")
        val board = Board(rookEnding)
        val king = assertNotNull(PremovePlan(board, Side.WHITE, queue).adding(move("g3h4"), 9))
        assertEquals(listOf("d1d5", "g3h4"), king.ucis())
        val rook = assertNotNull(PremovePlan(board, Side.WHITE, queue).adding(move("d1a1"), 9))
        assertEquals(listOf("d1a1"), rook.ucis())
    }

    @Test
    fun aPieceThatIsBackWhereItStartedGoesOn() {
        val queue = queue(rookEnding, "g3f3", "f3g3", "g3g2")
        assertEquals(listOf("g3f3", "f3g3", "g3g2"), queue.ucis())
    }

    @Test
    fun aPremoveCanTakeTheSquareOfAnotherPiece() {
        // The king recaptures on f4, and the rook then goes where the king was.
        val queue = queue(rookEnding, "g3f4", "d1d3", "d3g3", "g3g8")
        assertEquals(listOf("Kxf4", "Rd3", "Rg3", "Rg8"), queue.map { it.san })
        val moves = PremovePlan(Board(rookEnding), Side.WHITE, queue.take(3)).moves
        assertTrue(move("g3g8") in moves && move("g3h4") !in moves, "g3 now has the rook")
    }

    @Test
    fun aPlannedPromotionMovesAsItsNewPiece() {
        val queue = queue("4k3/P7/8/8/8/8/8/4K3 b - - 0 1", "a7a8n", "a8c7")
        assertEquals(listOf("a8=N", "Nc7"), queue.map { it.san })
        assertEquals(Piece(PieceKind.KNIGHT, Side.WHITE), queue.first().piece)
        assertEquals("axb8=Q", queue("1r2k3/P7/8/8/8/8/8/4K3 b - - 0 1", "a7b8q").single().san)
        assertEquals("axb8=Q", queue("4k3/P7/8/8/8/8/8/4K3 b - - 0 1", "a7b8q").single().san)
    }

    @Test
    fun castlingTakesTheRookAlongAndUsesUpTheRight() {
        val fen = "4k3/8/8/8/8/8/8/R3K2R b KQ - 0 1"
        val castled = queue(fen, "e1g1")
        assertEquals("O-O", castled.single().san)
        assertEquals(move("h1f1"), castled.single().rookMove)
        assertEquals(listOf("e1g1", "f1f7"), queue(fen, "e1g1", "f1f7").ucis())
        assertEquals("O-O-O", queue(fen, "e1c1").single().san)
        assertNull(queue(fen, "e1e2").single().rookMove)
        assertNull(PremovePlan(Board(fen), Side.WHITE, queue(fen, "e1e2", "e2e1")).adding(move("e1g1"), 9))
        // Moving the real rook again gives up castling.
        val rook = PremovePlan(Board(fen), Side.WHITE, castled).adding(move("h1h5"), 9)
        assertEquals(listOf("h1h5"), rook?.ucis())
    }

    @Test
    fun aPremoveOfACapturedPieceLeadsNowhere() {
        // Black took the rook that White wanted to move, and stands on its square.
        val before = queue(rookEnding, "d1d5", "g3f3")
        val moves = PremovePlan(Board("8/8/2k5/8/5P2/6K1/8/3r4 w - - 0 2"), Side.WHITE, before).moves
        assertTrue(moves.none { it.from == square("d1") || it.from == square("d5") })
        assertTrue(move("f3e2") in moves)
    }

    @Test
    fun refusesWhatThePieceCannotDo() {
        val plan = PremovePlan(Board(rookEnding), Side.WHITE, emptyList())
        for (uci in listOf("d1e2", "f4f6", "f8f7", "a1a2", "f4f5q")) assertNull(plan.adding(move(uci), 0), uci)
        val promoting = PremovePlan(Board("4k3/P7/8/8/8/8/8/4K3 b - - 0 1"), Side.WHITE, emptyList())
        assertNull(promoting.adding(move("a7a8"), 0), "the pawn has to become something")
    }

    // endregion
}
