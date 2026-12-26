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
        let environment = EnvironmentValues()
        let back = background.resolve(in: environment)
        let front = color.resolve(in: environment)
        let opacity = front.opacity
        func laid(_ value: Float, _ under: Float) -> Double { Double(value * opacity + under * (1 - opacity)) }
        let luminances = [
            luminance(laid(front.red, back.red), laid(front.green, back.green), laid(front.blue, back.blue)),
            luminance(Double(back.red), Double(back.green), Double(back.blue))
        ].sorted()
        return (luminances[1] + 0.05) / (luminances[0] + 0.05)
    }

    private func luminance(_ red: Double, _ green: Double, _ blue: Double) -> Double {
        func linear(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(red) + 0.7152 * linear(green) + 0.0722 * linear(blue)
    }
}
