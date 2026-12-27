import SwiftUI

/// Tells the player how the game ended and what they can do next, in a panel of our own. For the arrangements that have
/// a place for it beside or below the board.
struct ResultPanel: View {
    let result: PracticeResult
    let hasNext: Bool
    let onAction: (PracticeAction) -> Void

    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
                .scrollBounceBehavior(.basedOnSize)
                // SwiftUI extends a scroll view into any safe area it touches, where its content would leave the panel.
                .clipShape(.rect(cornerRadius: Radius.sheet))
        }
        .floatingSurface(.sheet, in: .rect(cornerRadius: Radius.sheet))
        .onAppear { isTitleFocused = true }
    }

    private var content: some View {
        ResultContent(
            result: result, hasNext: hasNext, isBrief: false, isTitleFocused: $isTitleFocused, onAction: onAction
        )
        .padding(.bottom, 18)
    }
}
