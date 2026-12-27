@preconcurrency import EndgameCore
import SwiftUI

/// Every colour of the app, named for its role. Read it from the environment: `@Environment(\.palette)`.
/// The values for each theme are in `ThemePalettes.swift`.
nonisolated struct Palette: Equatable {
    /// Behind everything.
    let surround: Color
    /// Tiles and grouped rows that sit on the surround.
    let card: Color
    /// Plain buttons inside a card or sheet, and empty progress tracks.
    let inset: Color

    let ink: Color
    let inkSecondary: Color
    /// Secondary text on a sheet, where what is behind can shine through.
    let inkSecondaryOnSheet: Color

    /// The main action on a screen, always a solid fill. Also links.
    let accent: Color
    let onAccent: Color
    /// Solved positions, progress and switches.
    let solved: Color
    let onSolved: Color
    let missed: Color
    let missedOutline: Color
    /// A bar that another one is compared with.
    let comparison: Color
    /// The track of a switch that is off, and the knob of any switch. A switch that is on uses `solved`.
    let switchOff: Color
    let switchKnob: Color

    // MARK: Floating controls

    /// Solid surfaces, for iOS 17 to 25 and for Reduce Transparency.
    let control: Color
    let sheet: Color
    /// Tints for Liquid Glass.
    let controlGlass: Color
    let sheetGlass: Color
    let controlEdge: Color
    let controlHighlight: Color
    let shadow: Color
    /// Behind the chosen item in a row.
    let chosen: Color
    /// Around a premove in a row of moves.
    let premoveOutline: Color

    let board: BoardPalette

    /// Since iOS 27 glass is lighter by itself. With the whole tint, secondary text would be hard to read in dark mode,
    /// and the glass would lose its edge in light mode.
    var controlGlassSinceIOS27: Color { controlGlass.opacity(0.25) }

    /// Laid over the glass of the system's sheets, which takes no tint. Otherwise plain buttons would hardly stand out
    /// from it in dark mode, and the controls behind it would look like stains.
    var sheetOverGlass: Color { sheet.opacity(0.8) }
}

nonisolated struct BoardPalette: Equatable {
    let lightSquare: Color
    let darkSquare: Color
    /// The squares of the last move and the chosen piece.
    let lightSquareMarked: Color
    let darkSquareMarked: Color
    let coordinateOnLight: Color
    let coordinateOnDark: Color
    let check: Color
    /// The arrow of a suggested move.
    let hint: Color
    /// The squares that premoves leave and reach.
    let lightSquarePremoved: Color
    let darkSquarePremoved: Color
    /// The edge of those squares, and what is behind the number of a premove.
    let premove: Color
    let onPremove = Color.white
    /// What a lesson draws to explain a step: outlines, brackets and arrows.
    let lessonMark: Color
    /// Laid over the squares of an area that a lesson outlines.
    let areaVeil = Color.white.opacity(0.24)

    /// Where the chosen piece can go.
    var destination: Color { coordinateOnDark.opacity(0.7) }
    /// The colour of premoves would hardly show on dark squares.
    func premoveDestination(onLightSquare isLight: Bool) -> Color { isLight ? premove.opacity(0.7) : destination }
}

extension EnvironmentValues {
    @Entry var palette = Palette.slateDark
    @Entry var pieceStyle = PieceStyle.soft
}

nonisolated extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
