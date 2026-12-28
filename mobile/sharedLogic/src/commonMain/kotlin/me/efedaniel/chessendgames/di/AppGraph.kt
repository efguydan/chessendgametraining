package me.efedaniel.chessendgames.di

import me.efedaniel.chessendgames.data.repository.ProgressRepository
import me.efedaniel.chessendgames.data.repository.SettingsRepository
import me.efedaniel.chessendgames.domain.model.ApproachCatalog
import me.efedaniel.chessendgames.domain.model.LessonCatalog
import me.efedaniel.chessendgames.domain.model.PositionCatalog
import me.efedaniel.chessendgames.presentation.store.PracticeStoreFactory

/** What an app gets from the shared code. Each platform has its own function that makes one. */
public interface AppGraph {
    public val positionCatalog: PositionCatalog
    public val lessonCatalog: LessonCatalog
    public val approachCatalog: ApproachCatalog
    public val practiceStoreFactory: PracticeStoreFactory
    public val progressRepository: ProgressRepository
    public val settingsRepository: SettingsRepository
}
