@preconcurrency import EndgameCore
import SwiftUI

/// Lets VoiceOver read every square and play by double tapping. Invisible, and out of the way of touches.
struct BoardAccessibility: View {
    let content: BoardContent
    let geometry: BoardGeometry
    let onAction: (BoardAction) -> Void

    @Namespace private var squares

    var body: some View {
        let destinations = content.destinations
        ZStack {
            ForEach(geometry.squaresInReadingOrder, id: \.index) { square in
                Color.clear
                    .frame(width: geometry.square, height: geometry.square)
                    .accessibilityElement()
                    .accessibilityLabel(label(for: square))
                    .accessibilityValue(value(for: square, isDestination: destinations.contains(square)))
                    .accessibilityAddTraits(content.selected == square ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction { onAction(.tap(square)) }
                    .accessibilityRotorEntry(id: square.index, in: squares)
                    .position(geometry.center(of: square))
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Chess board. \(content.position.spokenPosition)")
        .accessibilityRotor("Pieces") {
            ForEach(content.position.pieces, id: \.square.index) { placed in
                AccessibilityRotorEntry(label(for: placed.square), placed.square.index, in: squares)
            }
        }
        .accessibilityRotor("Moves for the chosen piece") {
            ForEach(destinations.sorted { $0.index < $1.index }, id: \.index) { square in
                AccessibilityRotorEntry(label(for: square), square.index, in: squares)
            }
        }
    }

    private func label(for square: Square) -> String {
        content.position.piece(at: square).map { "\($0.name), \(square.name)" } ?? square.name
    }

    private func value(for square: Square, isDestination: Bool) -> String {
        var values: [String] = []
        if isDestination { values.append(content.position.piece(at: square) == nil ? "can move here" : "can capture") }
        if content.checkedKing == square { values.append("in check") }
        if content.hint?.from == square { values.append("suggested piece") }
        if content.hint?.to == square { values.append("suggested square") }
        if content.lastMove?.to == square { values.append("just moved") }
        return values.joined(separator: ", ")
    }
}
