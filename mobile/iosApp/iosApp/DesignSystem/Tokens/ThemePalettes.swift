@preconcurrency import EndgameCore
import SwiftUI

extension AppTheme {
    /// A theme colours the app and the board together. The board is the same in dark and light.
    func palette(for scheme: ColorScheme) -> Palette {
        let isDark = scheme == .dark
        return switch self {
        case .slate: isDark ? .slateDark : .slateLight
        case .green: isDark ? .greenDark : .greenLight
        case .plum: isDark ? .plumDark : .plumLight
        case .terracotta: isDark ? .terracottaDark : .terracottaLight
        }
    }
}

nonisolated extension Palette {
    static let slateDark = dark(
        surround: 0x161C27, card: 0x212A39, inset: 0x2E394B, glass: 0x566A88,
        ink: 0xEEF2F8, inkSecondary: 0xA7B3C5, inkSecondaryOnSheet: 0xD0D8E4,
        accent: 0xF5F8FD, onAccent: 0x161C27, solved: 0x8FB8E8, onSolved: 0x0E1B2D,
        missed: 0xFF9DA0, missedOutline: 0xE8686E, comparison: 0x74839A, switchOff: 0x687891,
        premoveOutline: 0x5FCDAE, board: .slate
    )
    static let slateLight = light(
        surround: 0xF2F5FA, inset: 0xDEE6F1,
        ink: 0x182031, inkSecondary: 0x4F5C70, inkSecondaryOnSheet: 0x3F4B5E,
        accent: 0x1B2740, onAccent: 0xFFFFFF, solved: 0x3F669E, onSolved: 0xFFFFFF,
        missed: 0xA8283A, missedOutline: 0xD4505F, comparison: 0x93A2B8, switchOff: 0x8592A6,
        premoveOutline: 0x157A60, board: .slate
    )

    static let greenDark = dark(
        surround: 0x18211B, card: 0x232E26, inset: 0x2F3C33, glass: 0x46584C,
        ink: 0xF1F5EC, inkSecondary: 0xA9B8AB, inkSecondaryOnSheet: 0xD3DDD2,
        accent: 0x8FD07F, onAccent: 0x10200F, solved: 0x8FD07F, onSolved: 0x10200F,
        missed: 0xF2A48F, missedOutline: 0xE8836A, comparison: 0x7D9180, switchOff: 0x6B7D70,
        premoveOutline: 0xB79AF0, board: .green
    )
    static let greenLight = light(
        surround: 0xF4F7EF, inset: 0xE3EBDC,
        ink: 0x1B261E, inkSecondary: 0x556357, inkSecondaryOnSheet: 0x445247,
        accent: 0x2F7D45, onAccent: 0xFFFFFF, solved: 0x2F7D45, onSolved: 0xFFFFFF,
        missed: 0xA8401F, missedOutline: 0xD96A4D, comparison: 0x9DB09F, switchOff: 0x8A9A8C,
        premoveOutline: 0x6B3FC0, board: .green
    )

    static let plumDark = dark(
        surround: 0x1F1622, card: 0x2D2132, inset: 0x3D2E43, glass: 0x6E5578,
        ink: 0xF7F0F5, inkSecondary: 0xBDAABF, inkSecondaryOnSheet: 0xDFD0DD,
        accent: 0xFF9DB5, onAccent: 0x33101C, solved: 0xBBA5F4, onSolved: 0x1C1233,
        missed: 0xFFAA8F, missedOutline: 0xEE7A55, comparison: 0x8D7893, switchOff: 0x846C8D,
        premoveOutline: 0x5FCDAE, board: .plum
    )
    static let plumLight = light(
        surround: 0xFAF5F8, inset: 0xEFE3EC,
        ink: 0x2B1B30, inkSecondary: 0x65546A, inkSecondaryOnSheet: 0x54445A,
        accent: 0xB8325E, onAccent: 0xFFFFFF, solved: 0x6D4FB3, onSolved: 0xFFFFFF,
        missed: 0xA33A1C, missedOutline: 0xD9673F, comparison: 0xB39FB8, switchOff: 0x9A879F,
        premoveOutline: 0x157A60, board: .plum
    )

    static let terracottaDark = dark(
        surround: 0x201A17, card: 0x2E2622, inset: 0x3F352F, glass: 0x77665B,
        ink: 0xF8F1EA, inkSecondary: 0xBFB0A4, inkSecondaryOnSheet: 0xE0D3C8,
        accent: 0x5CC8C2, onAccent: 0x06211F, solved: 0x5CC8C2, onSolved: 0x06211F,
        missed: 0xFFA79B, missedOutline: 0xEE7466, comparison: 0x8C7D72, switchOff: 0x85746A,
        premoveOutline: 0xB7A8FF, board: .terracotta
    )
    static let terracottaLight = light(
        surround: 0xFBF6F0, inset: 0xF0E4D8,
        ink: 0x2C211B, inkSecondary: 0x66564B, inkSecondaryOnSheet: 0x54463C,
        accent: 0x0F7470, onAccent: 0xFFFFFF, solved: 0x0F7470, onSolved: 0xFFFFFF,
        missed: 0xA8321F, missedOutline: 0xD9604A, comparison: 0xB5A598, switchOff: 0x9C8C80,
        premoveOutline: 0x5B45C4, board: .terracotta
    )

    /// What every dark theme derives the same way.
    private static func dark(
        surround: UInt32, card: UInt32, inset: UInt32, glass: UInt32,
        ink: UInt32, inkSecondary: UInt32, inkSecondaryOnSheet: UInt32,
        accent: UInt32, onAccent: UInt32, solved: UInt32, onSolved: UInt32,
        missed: UInt32, missedOutline: UInt32, comparison: UInt32, switchOff: UInt32,
        premoveOutline: UInt32, board: BoardPalette
    ) -> Palette {
        Palette(
            surround: Color(hex: surround), card: Color(hex: card), inset: Color(hex: inset),
            ink: Color(hex: ink), inkSecondary: Color(hex: inkSecondary),
            inkSecondaryOnSheet: Color(hex: inkSecondaryOnSheet),
            accent: Color(hex: accent), onAccent: Color(hex: onAccent),
            solved: Color(hex: solved), onSolved: Color(hex: onSolved),
            missed: Color(hex: missed), missedOutline: Color(hex: missedOutline),
            comparison: Color(hex: comparison), switchOff: Color(hex: switchOff), switchKnob: Color(hex: ink),
            control: Color(hex: inset), sheet: Color(hex: card),
            controlGlass: Color(hex: glass).opacity(0.52), sheetGlass: Color(hex: card).opacity(0.62),
            controlEdge: .white.opacity(0.09), controlHighlight: .white.opacity(0.3),
            shadow: .black.opacity(0.3), chosen: Color(hex: ink).opacity(0.17),
            premoveOutline: Color(hex: premoveOutline), board: board
        )
    }

    /// What every light theme derives the same way.
    private static func light(
        surround: UInt32, inset: UInt32,
        ink: UInt32, inkSecondary: UInt32, inkSecondaryOnSheet: UInt32,
        accent: UInt32, onAccent: UInt32, solved: UInt32, onSolved: UInt32,
        missed: UInt32, missedOutline: UInt32, comparison: UInt32, switchOff: UInt32,
        premoveOutline: UInt32, board: BoardPalette
    ) -> Palette {
        Palette(
            surround: Color(hex: surround), card: .white, inset: Color(hex: inset),
            ink: Color(hex: ink), inkSecondary: Color(hex: inkSecondary),
            inkSecondaryOnSheet: Color(hex: inkSecondaryOnSheet),
            accent: Color(hex: accent), onAccent: Color(hex: onAccent),
            solved: Color(hex: solved), onSolved: Color(hex: onSolved),
            missed: Color(hex: missed), missedOutline: Color(hex: missedOutline),
            comparison: Color(hex: comparison), switchOff: Color(hex: switchOff), switchKnob: .white,
            control: .white, sheet: .white,
            controlGlass: .white.opacity(0.62), sheetGlass: .white.opacity(0.64),
            controlEdge: Color(hex: ink).opacity(0.09), controlHighlight: .white,
            shadow: Color(hex: ink).opacity(0.16), chosen: Color(hex: ink).opacity(0.11),
            premoveOutline: Color(hex: premoveOutline), board: board
        )
    }
}

nonisolated private extension BoardPalette {
    static let slate = BoardPalette(
        lightSquare: Color(hex: 0xE6ECF6), darkSquare: Color(hex: 0x617DB6),
        lightSquareMarked: Color(hex: 0xF0D56E), darkSquareMarked: Color(hex: 0xD3B448),
        coordinateOnLight: Color(hex: 0x46608F), coordinateOnDark: Color(hex: 0x0A1020),
        check: Color(hex: 0xC2123A), hint: Color(hex: 0xF2701D),
        lightSquarePremoved: Color(hex: 0x74CBAD), darkSquarePremoved: Color(hex: 0x45B896),
        premove: Color(hex: 0x07483A), lessonMark: Color(hex: 0x101D45)
    )

    static let green = BoardPalette(
        lightSquare: Color(hex: 0xE8EEDC), darkSquare: Color(hex: 0x6C9A67),
        lightSquareMarked: Color(hex: 0xD3E38C), darkSquareMarked: Color(hex: 0xA5C152),
        coordinateOnLight: Color(hex: 0x46703F), coordinateOnDark: Color(hex: 0x0D1F0C),
        check: Color(hex: 0xD7263D), hint: Color(hex: 0xF0A33A),
        lightSquarePremoved: Color(hex: 0xC2A6F2), darkSquarePremoved: Color(hex: 0xA584E3),
        premove: Color(hex: 0x3D1A80), lessonMark: Color(hex: 0x0F3013)
    )

    static let plum = BoardPalette(
        lightSquare: Color(hex: 0xF2E9F0), darkSquare: Color(hex: 0xA07CAD),
        lightSquareMarked: Color(hex: 0xF4CF68), darkSquareMarked: Color(hex: 0xDDB04A),
        coordinateOnLight: Color(hex: 0x7A5587), coordinateOnDark: Color(hex: 0x1B0B22),
        check: Color(hex: 0xB5123A), hint: Color(hex: 0xE4560F),
        lightSquarePremoved: Color(hex: 0x74CBAD), darkSquarePremoved: Color(hex: 0x45B896),
        premove: Color(hex: 0x07483A), lessonMark: Color(hex: 0x32103F)
    )

    static let terracotta = BoardPalette(
        lightSquare: Color(hex: 0xF4E8DA), darkSquare: Color(hex: 0xC4674F),
        lightSquareMarked: Color(hex: 0x8FD2CB), darkSquareMarked: Color(hex: 0x55ADA7),
        coordinateOnLight: Color(hex: 0x9C4430), coordinateOnDark: Color(hex: 0x1E0903),
        check: Color(hex: 0xA80F2B), hint: Color(hex: 0x2467C9),
        lightSquarePremoved: Color(hex: 0xC2B4FF), darkSquarePremoved: Color(hex: 0xA794F6),
        premove: Color(hex: 0x33207F), lessonMark: Color(hex: 0x3E1006)
    )
}
