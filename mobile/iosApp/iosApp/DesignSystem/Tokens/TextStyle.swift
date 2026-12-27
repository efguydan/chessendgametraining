import SwiftUI

/// The app's type scale. Every size grows with the player's text size.
nonisolated enum TextStyle {
    case resultTitle
    /// The name of the app, beside its icon.
    case appTitle
    /// What the player has to do in a position.
    case goal
    case mainAction
    case sectionTitle
    /// A number to tap.
    case number
    case cardTitle
    case screenTitle
    case status
    case body
    /// Words that stand out in a `body` text.
    case strongBody
    case rowTitle
    case action
    case move
    /// A move that has not been played yet.
    case premove
    /// Above a group of rows.
    case groupTitle
    case label
    case detail
    /// Under a picture to choose, or at the end of a row.
    case smallLabel
    /// Explains the row it is in.
    case note
    case caption
    case toolLabel

    fileprivate var size: CGFloat {
        switch self {
        case .resultTitle: 34
        case .appTitle, .goal: 22
        case .mainAction, .sectionTitle: 19
        case .number: 18
        case .cardTitle, .screenTitle, .status, .body, .strongBody: 17
        case .rowTitle, .action, .move, .premove: 16
        case .groupTitle, .label, .detail: 15
        case .smallLabel, .note: 14
        case .caption, .toolLabel: 13
        }
    }

    fileprivate var weight: FigtreeWeight {
        switch self {
        case .resultTitle, .appTitle, .goal, .mainAction, .sectionTitle, .strongBody: .extraBold
        case .number, .cardTitle, .screenTitle, .rowTitle, .action, .move, .groupTitle: .bold
        case .status, .premove, .label, .smallLabel, .toolLabel: .semiBold
        case .body, .detail, .note, .caption: .medium
        }
    }

    fileprivate var growsLike: Font.TextStyle {
        switch self {
        case .resultTitle: .largeTitle
        case .appTitle, .goal: .title2
        case .mainAction, .sectionTitle, .number: .title3
        case .cardTitle, .screenTitle: .headline
        case .status, .body, .strongBody: .body
        case .rowTitle, .action, .move, .premove: .callout
        case .groupTitle, .label, .detail, .smallLabel, .note: .subheadline
        case .caption, .toolLabel: .footnote
        }
    }

    fileprivate var tracking: CGFloat {
        switch self {
        case .resultTitle: -0.5
        case .appTitle, .goal: -0.2
        default: 0
        }
    }
}

nonisolated enum FigtreeWeight: Int, CaseIterable {
    case medium, semiBold, bold, extraBold, black

    var fontName: String {
        switch self {
        case .medium: "Figtree-Medium"
        case .semiBold: "Figtree-SemiBold"
        case .bold: "Figtree-Bold"
        case .extraBold: "Figtree-ExtraBold"
        case .black: "Figtree-Black"
        }
    }

    /// One step heavier, for the Bold Text setting, which does not reach custom fonts on its own.
    var heavier: FigtreeWeight { FigtreeWeight(rawValue: rawValue + 1) ?? self }
}

extension View {
    func textStyle(_ style: TextStyle) -> some View { modifier(TextStyleModifier(style: style)) }
}

extension TextStyle {
    /// For a part of a text. A view takes `textStyle(_:)`, which also follows the Bold Text setting.
    func font(isBold: Bool) -> Font {
        .custom((isBold ? weight.heavier : weight).fontName, size: size, relativeTo: growsLike)
    }

    /// The same font for UIKit, which draws the navigation bar.
    func uiFont(growingLike style: UIFont.TextStyle, isBold: Bool, upTo maximum: CGFloat) -> UIFont {
        let name = (isBold ? weight.heavier : weight).fontName
        let font = UIFont(name: name, size: size) ?? .systemFont(ofSize: size)
        return UIFontMetrics(forTextStyle: style).scaledFont(for: font, maximumPointSize: maximum)
    }
}

private struct TextStyleModifier: ViewModifier {
    let style: TextStyle
    @Environment(\.legibilityWeight) private var legibilityWeight

    func body(content: Content) -> some View {
        content
            .font(style.font(isBold: legibilityWeight == .bold))
            .tracking(style.tracking)
    }
}
