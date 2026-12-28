@testable import Endgames
import SwiftUI
import Testing

/// Names to choose from, in a card on a phone that is 320 points wide with Display Zoom.
struct ChoicesTests {
    private static let sounds = SoundSet.allCases.map(\.name)
    private static let width: CGFloat = 320 - 2 * (Spacing.large + RowMetrics.margin)

    @Test(arguments: DynamicTypeSize.allCases)
    func soundsStandInAColumnBeforeOneIsCutOff(textSize: DynamicTypeSize) throws {
        #expect(try isColumn(Self.sounds, width: Self.width, at: textSize) == (textSize >= .xxLarge))
        // On every other iPhone there is room.
        #expect(try isColumn(Self.sounds, width: 375 - 60, at: textSize) == textSize.isAccessibilitySize)
    }

    @Test(arguments: DynamicTypeSize.allCases)
    func theOtherChoicesStayInARow(textSize: DynamicTypeSize) throws {
        for names in [
            OpponentStrength.allCases.map(\.name), ["Ask me", "Finish it", "Play on"], ["System", "Light", "Dark"]
        ] {
            #expect(try isColumn(names, width: Self.width, at: textSize) == textSize.isAccessibilitySize)
        }
    }

    @Test func aNameMayShrinkButNotBeCutOff() {
        // Two segments of 50 points, with 42 for the name.
        #expect(SegmentLayout.fitsInRow([60, 10], width: 104))
        #expect(!SegmentLayout.fitsInRow([10, 60.1], width: 104))
    }

    private func isColumn(_ names: [String], width: CGFloat, at textSize: DynamicTypeSize) throws -> Bool {
        _ = try appFont(.bold, size: 16)
        let options = names.map { ($0, $0) }
        let choice = SegmentedChoice(name: "", options: options, selection: names[0], place: .card) { _ in }
        let size = UIHostingController(rootView: choice.dynamicTypeSize(textSize))
            .sizeThatFits(in: CGSize(width: width, height: 2000))
        return size.height > 2 * ControlSize.touch
    }
}
