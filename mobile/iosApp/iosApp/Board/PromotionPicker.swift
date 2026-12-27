@preconcurrency import EndgameCore
import SwiftUI

/// Asks what a pawn becomes, over the board, starting at the square it reached.
struct PromotionPicker: View {
    let promotion: BoardContent.Promotion
    let geometry: BoardGeometry
    let onAction: (BoardAction) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        let start = geometry.center(of: promotion.to)
        let height = geometry.square * CGFloat(promotion.choices.count)
        let opensDown = start.y < geometry.side / 2
        let edge = opensDown ? start.y - geometry.square / 2 : start.y + geometry.square / 2 - height

        ZStack {
            palette.board.coordinateOnDark.opacity(0.45)
                .contentShape(.rect)
                .onTapGesture { onAction(.cancelPromotion) }
                .accessibilityHidden(true)

            VStack(spacing: 0) {
                ForEach(opensDown ? promotion.choices : promotion.choices.reversed(), id: \.code) { kind in
                    Button { onAction(.promote(kind)) } label: {
                        PieceImage(piece: Piece(kind: kind, side: promotion.side))
                            .padding(geometry.square * 0.05)
                            .frame(width: geometry.square, height: geometry.square)
                            .contentShape(.rect)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Promote to \(kind.name)")
                }
            }
            .background(palette.board.lightSquare, in: .rect(cornerRadius: Radius.tile))
            .shadow(color: palette.shadow, radius: 12, y: 6)
            .position(x: start.x, y: edge + height / 2)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onAction(.cancelPromotion) }
    }
}
