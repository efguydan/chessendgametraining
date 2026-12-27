package me.efedaniel.chessendgames.domain.model

/** Every line the player has explored from a starting position, with a cursor on the current move. */
internal class MoveTree(val start: Board) {

    class Node(val id: Int, val parent: Int?, val played: PlayedMove) {
        internal val children = mutableListOf<Int>()

        /** The continuation visited last, so stepping forward retraces the same line. */
        internal var lastVisited: Int? = null

        /** The game ended here by agreement. */
        internal var isDrawAgreed = false
    }

    /** `null` at the starting position. */
    var current: Int? = null
        private set

    private val nodes = mutableMapOf<Int, Node>()
    private val firstMoves = mutableListOf<Int>()
    private var lastVisitedFirst: Int? = null
    private var nextId = 0

    val isEmpty: Boolean get() = nodes.isEmpty()
    val board: Board get() = nodes[current]?.played?.board ?: start
    val game: Game
        get() = Game(start, pathTo(current).map { it.played }, isDrawAgreed = nodes[current]?.isDrawAgreed == true)

    /** The current line from the first move, continuing past the cursor to its end. */
    val line: List<Node>
        get() = pathTo(current) + generateSequence(continuationOf(current), ::continuationOf).mapNotNull(nodes::get)

    /** The moves tried in the same position as [id], including [id] itself. */
    fun alternativesTo(id: Int): List<Node> {
        val node = nodes[id] ?: return emptyList()
        return childrenOf(node.parent).mapNotNull(nodes::get)
    }

    val canStepBack: Boolean get() = current != null
    val canStepForward: Boolean get() = continuationOf(current) != null

    /**
     * Plays a move from the cursor, reusing the existing branch when it was tried before. A draw that was agreed there
     * no longer stands, because the game goes on.
     */
    fun play(move: Move): PlayedMove? {
        val existing = childrenOf(current).firstNotNullOfOrNull { id -> nodes[id]?.takeIf { it.played.move == move } }
        if (existing != null) {
            existing.isDrawAgreed = false
            goTo(existing.id)
            return existing.played
        }
        val played = game.playing(move)?.history?.last() ?: return null
        val node = Node(nextId, parent = current, played)
        nextId += 1
        childrenOf(current) += node.id
        nodes[node.id] = node
        goTo(node.id)
        return played
    }

    /** Ends the game in the current position, which must not be the starting one. */
    fun agreeToDraw() {
        nodes[current]?.isDrawAgreed = true
    }

    fun goTo(id: Int?) {
        if (id == null) {
            current = null
            return
        }
        var node = nodes[id] ?: return
        current = id
        while (true) {
            val parent = nodes[node.parent] ?: break
            parent.lastVisited = node.id
            node = parent
        }
        lastVisitedFirst = node.id
    }

    fun stepBack() {
        val node = nodes[current] ?: return
        goTo(node.parent)
    }

    fun stepForward() {
        continuationOf(current)?.let(::goTo)
    }

    fun goToEnd() {
        line.lastOrNull()?.let { goTo(it.id) }
    }

    /** Removes a move and everything after it. */
    fun remove(id: Int) {
        val node = nodes[id] ?: return
        if (pathTo(current).any { it.id == id }) goTo(node.parent)
        childrenOf(node.parent) -= id
        val parent = nodes[node.parent]
        if (parent != null) {
            if (parent.lastVisited == id) parent.lastVisited = null
        } else if (lastVisitedFirst == id) {
            lastVisitedFirst = null
        }
        val pending = mutableListOf(id)
        while (pending.isNotEmpty()) {
            nodes.remove(pending.removeAt(pending.lastIndex))?.let { pending += it.children }
        }
    }

    private fun childrenOf(id: Int?): MutableList<Int> =
        if (id == null) firstMoves else nodes[id]?.children ?: mutableListOf()

    private fun continuationOf(id: Int?): Int? {
        val visited = if (id == null) lastVisitedFirst else nodes[id]?.lastVisited
        return visited ?: childrenOf(id).firstOrNull()
    }

    private fun pathTo(id: Int?): List<Node> =
        generateSequence(nodes[id]) { nodes[it.parent] }.toList().asReversed()
}
