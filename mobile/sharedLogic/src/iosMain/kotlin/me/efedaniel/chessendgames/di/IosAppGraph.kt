package me.efedaniel.chessendgames.di

import dev.zacsweers.metro.AppScope
import dev.zacsweers.metro.DependencyGraph
import dev.zacsweers.metro.Provides
import dev.zacsweers.metro.createGraphFactory
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import me.efedaniel.chessendgames.data.local.ApproachCatalogException
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.LessonCatalogException
import me.efedaniel.chessendgames.data.local.NoCloudStore
import me.efedaniel.chessendgames.data.local.PlatformEngine
import me.efedaniel.chessendgames.data.local.PositionCatalogException
import me.efedaniel.chessendgames.data.local.parseApproachCatalog
import me.efedaniel.chessendgames.data.local.parseLessonCatalog
import me.efedaniel.chessendgames.data.local.parsePositionCatalog
import me.efedaniel.chessendgames.data.repository.AppUserAgent
import me.efedaniel.chessendgames.domain.model.ApproachCatalog
import me.efedaniel.chessendgames.domain.model.LessonCatalog
import me.efedaniel.chessendgames.domain.model.PositionCatalog
import me.efedaniel.chessendgames.persistence.PreferencesFiles
import me.efedaniel.chessendgames.persistence.UbiquitousCloudStore
import okio.FileSystem
import okio.Path
import okio.Path.Companion.toPath
import platform.Foundation.NSApplicationSupportDirectory
import platform.Foundation.NSSearchPathForDirectoriesInDomains
import platform.Foundation.NSUserDomainMask

// Metro needs the final graph in platform code, where the platform's bindings are visible.
@DependencyGraph(AppScope::class)
internal interface IosAppGraph : AppGraph {

    /** For the test that a graph with its own storage stays off iCloud. */
    val cloudStore: CloudStore

    @DependencyGraph.Factory
    interface Factory {
        fun create(
            @Provides engine: PlatformEngine,
            @Provides catalog: PositionCatalog,
            @Provides lessons: LessonCatalog,
            @Provides approaches: ApproachCatalog,
            @Provides files: PreferencesFiles,
            @Provides cloud: CloudStore,
            @Provides userAgent: AppUserAgent,
        ): IosAppGraph
    }
}

/**
 * Makes everything the app gets from the shared code. Call it once and keep the result, because the player's files
 * can only be open once.
 *
 * @param endgamesJson The contents of `endgamedatabase.json`.
 * @param matePuzzlesJson The contents of `checkmate.json`.
 * @param composersJson The contents of `composers.json`.
 * @param correctionsJson The contents of `corrections.json`.
 * @param lessonsJson The contents of `lessons.json`.
 * @param approachesJson The contents of `approaches.json`.
 * @param userAgent How the app names itself to Lichess, such as `ChessEndgamesTraining/1.0`.
 */
@Throws(PositionCatalogException::class, LessonCatalogException::class, ApproachCatalogException::class)
public fun createIosAppGraph(
    engine: PlatformEngine,
    endgamesJson: String,
    matePuzzlesJson: String,
    composersJson: String,
    correctionsJson: String,
    lessonsJson: String,
    approachesJson: String,
    userAgent: String,
): AppGraph = createGraph(
    engine, endgamesJson, matePuzzlesJson, composersJson, correctionsJson, lessonsJson, approachesJson, userAgent,
    ::applicationSupport, UbiquitousCloudStore(key = "progress"),
)

/**
 * The same for tests and trial runs. Progress and settings live in [storageDirectory] and never reach iCloud,
 * whatever the sync setting says.
 *
 * @param storageDirectory The path of a folder that no other graph uses. An empty one gives a clean start.
 */
@Throws(PositionCatalogException::class, LessonCatalogException::class, ApproachCatalogException::class)
public fun createIosAppGraph(
    engine: PlatformEngine,
    endgamesJson: String,
    matePuzzlesJson: String,
    composersJson: String,
    correctionsJson: String,
    lessonsJson: String,
    approachesJson: String,
    userAgent: String,
    storageDirectory: String,
): AppGraph = createGraph(
    engine, endgamesJson, matePuzzlesJson, composersJson, correctionsJson, lessonsJson, approachesJson, userAgent,
    { storageDirectory.toPath() }, NoCloudStore,
)

internal fun createGraph(
    engine: PlatformEngine,
    endgamesJson: String,
    matePuzzlesJson: String,
    composersJson: String,
    correctionsJson: String,
    lessonsJson: String,
    approachesJson: String,
    userAgent: String,
    directory: () -> Path,
    cloud: CloudStore,
): IosAppGraph {
    val catalog = parsePositionCatalog(endgamesJson, matePuzzlesJson, composersJson, correctionsJson)
    val lessons = parseLessonCatalog(lessonsJson)
    return createGraphFactory<IosAppGraph.Factory>().create(
        engine,
        catalog,
        lessons,
        parseApproachCatalog(approachesJson, catalog, lessons),
        PreferencesFiles(FileSystem.SYSTEM, CoroutineScope(SupervisorJob() + PlatformDispatchers.io), directory),
        cloud,
        AppUserAgent(userAgent),
    ).also {
        // Nothing exists until it is asked for. Asking now reads the player's files before the first screen, and
        // starts syncing even if no screen shows progress.
        it.progressRepository
    }
}

private fun applicationSupport(): Path =
    (NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, true).first() as String)
        .toPath() / "datastore"
