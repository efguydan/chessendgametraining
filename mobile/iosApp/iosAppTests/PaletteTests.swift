@testable import Endgames
import CoreText
@preconcurrency import EndgameCore
import SwiftUI
import Testing

struct PaletteTests {
    private static let palettes = AppTheme.allCases.flatMap { [$0.palette(for: .dark), $0.palette(for: .light)] }

    @Test func textIsReadableInEveryTheme() {
        for palette in Self.palettes {
            for background in [palette.surround, palette.card, palette.inset, palette.control, palette.sheet] {
                #expect(contrast(palette.ink, background) >= 4.5)
                #expect(contrast(palette.inkSecondary, background) >= 4.5)
            }
            #expect(contrast(palette.inkSecondaryOnSheet, palette.sheet) >= 4.5)
            #expect(contrast(palette.onAccent, palette.accent) >= 4.5)
            #expect(contrast(palette.onSolved, palette.solved) >= 4.5)
            #expect(contrast(palette.missed, palette.card) >= 4.5)
            #expect(contrast(palette.accent, palette.surround) >= 4.5)
            #expect(contrast(palette.premoveOutline, palette.control) >= 3)
        }
    }

    /// Tests cannot see glass. In screenshots, dark glass without a tint looks like the surround behind it on iOS 26,
    /// and like the surround under 14% white on iOS 27. The tint then mixes with that.
    @Test func secondaryTextIsReadableOnDarkGlass() {
        for palette in AppTheme.allCases.map({ $0.palette(for: .dark) }) {
            let lighterGlass = laid(.white.opacity(0.14), over: palette.surround)
            #expect(contrast(palette.inkSecondary, laid(palette.controlGlass, over: palette.surround)) >= 4.5)
            #expect(contrast(palette.inkSecondary, laid(palette.controlGlassSinceIOS27, over: lighterGlass)) >= 4.5)
        }
    }

    @Test func theBoardIsReadableInEveryTheme() {
        for board in Self.palettes.map(\.board) {
            #expect(contrast(board.coordinateOnLight, board.lightSquare) >= 4.5)
            #expect(contrast(board.coordinateOnDark, board.darkSquare) >= 4.5)
            #expect(contrast(board.coordinateOnDark, board.darkSquareMarked) >= 4.5)
            #expect(contrast(board.coordinateOnLight, board.lightSquareMarked) >= 3)
            #expect(contrast(board.onPremove, board.premove) >= 4.5)
            #expect(contrast(board.coordinateOnDark, board.darkSquarePremoved) >= 4.5)
            #expect(contrast(board.coordinateOnLight, board.lightSquarePremoved) >= 2.7)
            for (square, isLight) in [(board.lightSquare, true), (board.darkSquare, false)] {
                #expect(contrast(board.destination, square) >= 3)
                #expect(contrast(board.premoveDestination(onLightSquare: isLight), square) >= 3)
            }
            for square in [board.lightSquarePremoved, board.darkSquarePremoved] {
                #expect(contrast(board.premove, square) >= 3)
            }
        }
    }

    @Test func theMarksOfALessonShowOnEverySquare() {
        for board in Self.palettes.map(\.board) {
            let veiled = [board.lightSquare, board.darkSquare].map { laid(board.areaVeil, over: $0) }
            let marked = [board.lightSquareMarked, board.darkSquareMarked]
            for ground in [board.lightSquare, board.darkSquare] + marked + veiled {
                #expect(contrast(board.lessonMark, ground) >= 3)
            }
            #expect(contrast(board.coordinateOnLight, veiled[0]) >= 4.5)
            #expect(contrast(board.coordinateOnDark, veiled[1]) >= 4.5)
        }
    }

    @Test func theFontIsBundled() throws {
        let bundle = Bundle(for: AppServices.self)
        let files = try #require(bundle.object(forInfoDictionaryKey: "UIAppFonts") as? [String])
        let names = try files.flatMap { file in
            let url = try #require(bundle.url(forResource: file, withExtension: nil))
            let fonts = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor] ?? []
            return fonts.compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }
        }
        for weight in FigtreeWeight.allCases {
            #expect(names.contains(weight.fontName))
        }
    }

    /// WCAG contrast, with a translucent colour laid over the background first.
    private func contrast(_ color: Color, _ background: Color) -> Double {
        let luminances = [luminance(laid(color, over: background)), luminance(background)].sorted()
        return (luminances[1] + 0.05) / (luminances[0] + 0.05)
    }

    /// The solid colour that a translucent one gives over a solid one.
    private func laid(_ color: Color, over background: Color) -> Color {
        let front = color.resolve(in: EnvironmentValues())
        let back = background.resolve(in: EnvironmentValues())
        func mixed(_ value: Float, _ under: Float) -> Double {
            Double(value * front.opacity + under * (1 - front.opacity))
        }
        return Color(
            .sRGB, red: mixed(front.red, back.red), green: mixed(front.green, back.green),
            blue: mixed(front.blue, back.blue)
        )
    }

    private func luminance(_ color: Color) -> Double {
        let color = color.resolve(in: EnvironmentValues())
        return Double(0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue)
    }
}
