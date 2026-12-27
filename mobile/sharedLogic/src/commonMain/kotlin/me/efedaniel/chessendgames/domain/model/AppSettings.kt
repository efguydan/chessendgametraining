package me.efedaniel.chessendgames.domain.model

public data class AppSettings(
    val practice: PracticeSettings = PracticeSettings(),
    val appearance: AppearanceSettings = AppearanceSettings(),
    /** Share progress between the player's devices. */
    val syncsProgress: Boolean = true,
)

/** What to do once the opponent has a bare king against a queen or rook. */
public enum class TrivialPositions { ASK, SOLVE, PLAY_ON }

public data class PracticeSettings(
    val useTablebase: Boolean = true,
    val countsRepetition: Boolean = true,
    val searchDepth: Int = 20,
    val searchSeconds: Int = 10,
    val trivialPositions: TrivialPositions = TrivialPositions.ASK,
    /** Off by default, because the number can give the answer away. */
    val showsMovesToMate: Boolean = false,
    /** The player can already move while the opponent is thinking. */
    val allowsPremoves: Boolean = true,
)

/** How the app looks. These are only names: the colours and drawings belong to each platform's design system. */
public data class AppearanceSettings(
    val theme: AppTheme = AppTheme.SLATE,
    val mode: AppearanceMode = AppearanceMode.SYSTEM,
    val pieces: PieceStyle = PieceStyle.SOFT,
)

/** Colours both the app and the board. */
public enum class AppTheme { SLATE, GREEN, PLUM, TERRACOTTA }

public enum class AppearanceMode {
    /** Follows the device. */
    SYSTEM,
    LIGHT,
    DARK,
}

public enum class PieceStyle { SOFT, CLASSIC }
