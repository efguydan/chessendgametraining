package me.efedaniel.chessendgames.di

import dev.zacsweers.metro.AppScope
import dev.zacsweers.metro.BindingContainer
import dev.zacsweers.metro.ContributesTo
import dev.zacsweers.metro.Provides
import dev.zacsweers.metro.SingleIn
import io.ktor.client.engine.HttpClientEngine
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import me.efedaniel.chessendgames.data.local.CloudStore
import me.efedaniel.chessendgames.data.local.PlatformChessEngine
import me.efedaniel.chessendgames.data.local.PlatformEngine
import me.efedaniel.chessendgames.data.repository.AppUserAgent
import me.efedaniel.chessendgames.data.repository.LichessTablebase
import me.efedaniel.chessendgames.data.repository.ProgressRepository
import me.efedaniel.chessendgames.data.repository.ResultRecorder
import me.efedaniel.chessendgames.data.repository.SavedSettingsRepository
import me.efedaniel.chessendgames.data.repository.SettingsRepository
import me.efedaniel.chessendgames.data.repository.SyncedProgressRepository
import me.efedaniel.chessendgames.domain.usecase.MoveAdvisor
import me.efedaniel.chessendgames.persistence.DataStoreProgressStorage
import me.efedaniel.chessendgames.persistence.DataStoreSettingsStorage
import me.efedaniel.chessendgames.persistence.PreferencesFiles
import kotlin.time.TimeSource

@ContributesTo(AppScope::class)
@BindingContainer
internal object CommonBindings {

    @Provides
    fun dispatchers(): AppDispatchers = PlatformDispatchers

    @Provides
    @SingleIn(AppScope::class)
    fun moveAdvisor(engine: PlatformEngine, httpEngine: HttpClientEngine, userAgent: AppUserAgent): MoveAdvisor =
        MoveAdvisor(
            PlatformChessEngine(engine),
            LichessTablebase(httpEngine, userAgent, TimeSource.Monotonic),
        )

    @Provides
    @SingleIn(AppScope::class)
    fun savedSettingsRepository(files: PreferencesFiles, dispatchers: AppDispatchers): SavedSettingsRepository =
        SavedSettingsRepository(DataStoreSettingsStorage(files.open("settings")), serialScope(dispatchers))

    @Provides
    fun settingsRepository(repository: SavedSettingsRepository): SettingsRepository = repository

    @Provides
    @SingleIn(AppScope::class)
    fun syncedProgressRepository(
        files: PreferencesFiles,
        cloud: CloudStore,
        settings: SavedSettingsRepository,
        dispatchers: AppDispatchers,
    ): SyncedProgressRepository = SyncedProgressRepository(
        storage = DataStoreProgressStorage(files.open("progress")),
        cloud = cloud,
        isSyncEnabled = settings.syncsProgress,
        scope = serialScope(dispatchers),
    )

    @Provides
    fun progressRepository(repository: SyncedProgressRepository): ProgressRepository = repository

    @Provides
    fun resultRecorder(repository: SyncedProgressRepository): ResultRecorder = repository

    private fun serialScope(dispatchers: AppDispatchers) =
        CoroutineScope(SupervisorJob() + dispatchers.default.limitedParallelism(1))
}
