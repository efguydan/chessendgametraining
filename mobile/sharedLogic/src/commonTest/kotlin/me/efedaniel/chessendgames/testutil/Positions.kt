package me.efedaniel.chessendgames.testutil

import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.domain.model.PositionCatalog
import okio.FileSystem
import okio.Path.Companion.toPath
import okio.SYSTEM

internal expect fun environmentVariable(name: String): String?

/** One of upstream's position files. The build script says where they are. */
internal fun positionsFile(name: String): String {
    val directory = checkNotNull(environmentVariable("POSITIONS_DIR")) { "run the tests with Gradle" }
    return FileSystem.SYSTEM.read(directory.toPath() / name) { readUtf8() }
}

/** The positions the app ships with. */
internal val bundledCatalog: PositionCatalog by lazy {
    parsePositionCatalog(positionsFile("endgamedatabase.json"), positionsFile("checkmate.json"))
}
