@testable import Endgames
import SwiftUI
import Testing

/// Names to choose from, in a card.
struct ChoicesTests {
    private static let sounds = SoundSet.allCases.map(\.name)
    /// On a phone that is 320 points wide with Display Zoom, on an iPhone SE, and on an iPhone 18 Pro.
    private nonisolated static let cards: [CGFloat] = [260, 315, 342]
    private nonisolated static let textSizes = DynamicTypeSize.allCases.filter { !$0.isAccessibilitySize }

    /// None is cut off, and none is much smaller than the others.
    @Test(arguments: textSizes, cards)
    func theNamesOfTheSoundsHaveRoom(textSize: DynamicTypeSize, card: CGFloat) throws {
        let names = try Self.sounds.map { try width(of: $0, at: textSize) }
        let widths = try #require(SegmentLayout.widths(names, in: card - 2 * Spacing.tight))
        #expect(abs(widths.reduce(0, +) + 3 * Spacing.tight - (card - 2 * Spacing.tight)) < 0.01)
        for (name, width) in zip(names, widths) { #expect(width - 2 * SegmentLayout.margin >= name * 0.85) }
        #expect(try height(Self.sounds, width: card, at: textSize) == ControlSize.touch + 2 * Spacing.tight)
    }

    /// As they were before there were four names in a card.
    @Test(arguments: textSizes, cards)
    func theOtherChoicesAreAllAsWide(textSize: DynamicTypeSize, card: CGFloat) throws {
        for names in [OpponentStrength.allCases.map(\.name), ["Ask me", "Finish it", "Play on"]] {
            let names = try names.map { try width(of: $0, at: textSize) }
            let widths = try #require(SegmentLayout.widths(names, in: card - 2 * Spacing.tight))
            #expect(Set(widths).count == 1)
        }
    }

    @Test func veryLargeTextStandsInAColumn() throws {
        #expect(try height(Self.sounds, width: 342, at: .accessibility1) == 4 * ControlSize.touch + 5 * Spacing.tight)
    }

    @Test func longNamesGetMoreRoomBeforeThereIsAColumn() throws {
        // Two choices with 100 points for their names, 8 beside each and 4 between them.
        func widths(_ names: [CGFloat]) -> [CGFloat]? { SegmentLayout.widths(names, in: 120) }
        #expect(widths([50, 10]) == [58, 58])
        // A little smaller is fine.
        #expect(widths([58, 10]) == [58, 58])
        #expect(widths([70, 10]) == [88, 28])
        #expect(try #require(widths([90, 20])).reduce(0, +) == 116)
        #expect(widths([90, 30]) == nil)
    }

    private func width(of name: String, at textSize: DynamicTypeSize) throws -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(textSize))
        // With the Bold Text setting, which takes a little more.
        let font = UIFontMetrics(forTextStyle: .callout).scaledFont(
            for: try appFont(.extraBold, size: 16), compatibleWith: traits
        )
        return (name as NSString).size(withAttributes: [.font: font]).width
    }

    private func height(_ names: [String], width: CGFloat, at textSize: DynamicTypeSize) throws -> CGFloat {
        _ = try appFont(.bold, size: 16)
        let options = names.map { ($0, $0) }
        let choice = SegmentedChoice(name: "", options: options, selection: names[0], place: .card) { _ in }
        return UIHostingController(rootView: choice.dynamicTypeSize(textSize))
            .sizeThatFits(in: CGSize(width: width, height: 2000)).height
    }
}
