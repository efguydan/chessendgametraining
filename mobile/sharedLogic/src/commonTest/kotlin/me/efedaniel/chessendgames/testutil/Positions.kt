package me.efedaniel.chessendgames.testutil

import me.efedaniel.chessendgames.data.local.parseApproachCatalog
import me.efedaniel.chessendgames.data.local.parseLessonCatalog
import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.domain.model.ApproachCatalog
import me.efedaniel.chessendgames.domain.model.LessonCatalog
import me.efedaniel.chessendgames.domain.model.PositionCatalog
import okio.FileSystem
import okio.Path
import okio.Path.Companion.toPath
import okio.SYSTEM

internal expect fun environmentVariable(name: String): String?

/** One of upstream's position files. The build script says where they are. */
internal fun positionsFile(name: String): String = read(path("POSITIONS_DIR") / name)

internal fun lessonsFile(): String = read(path("CONTENT_DIR") / "lessons.json")

internal fun approachesFile(): String = read(path("CONTENT_DIR") / "approaches.json")

internal fun composersFile(): String = read(path("CONTENT_DIR") / "composers.json")

internal fun correctionsFile(): String = read(path("CONTENT_DIR") / "corrections.json")

private fun path(variable: String): Path =
    checkNotNull(environmentVariable(variable)) { "run the tests with Gradle" }.toPath()

private fun read(path: Path): String = FileSystem.SYSTEM.read(path) { readUtf8() }

/** The positions the app ships with. */
internal val bundledCatalog: PositionCatalog by lazy {
    parsePositionCatalog(
        positionsFile("endgamedatabase.json"), positionsFile("checkmate.json"), composersFile(), correctionsFile(),
    )
}

/** The lessons the app ships with. */
internal val bundledLessons: LessonCatalog by lazy { parseLessonCatalog(lessonsFile()) }

/** What the app ships with about the subcategories. */
internal val bundledApproaches: ApproachCatalog by lazy {
    parseApproachCatalog(approachesFile(), bundledCatalog, bundledLessons)
}
