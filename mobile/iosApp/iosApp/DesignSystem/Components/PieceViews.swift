@preconcurrency import EndgameCore
import SwiftUI

/// A piece in the player's chosen drawings.
struct PieceImage: View {
    let piece: Piece
    @Environment(\.pieceStyle) private var pieceStyle

    var body: some View {
        Image(pieceStyle.imageName(for: piece))
            .resizable()
            .aspectRatio(contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// A piece on a rounded square, or two on a dark and a light one, as an icon.
struct PieceTile: View {
    let pieces: [Piece]
    /// `nil` takes the width there is.
    let width: CGFloat?
    let height: CGFloat
    let pieceSize: CGFloat
    var radius = Radius.tile
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(pieces.enumerated()), id: \.offset) { index, piece in
                // Each half has its own corners. Clipping both together rounds the inner corners a little too.
                let leading = index == 0 ? radius : 0
                let trailing = index == pieces.count - 1 ? radius : 0
                PieceImage(piece: piece)
                    .frame(width: pieceSize, height: pieceSize)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(
                        index.isMultiple(of: 2) ? palette.board.darkSquare : palette.board.lightSquare,
                        in: .rect(
                            topLeadingRadius: leading, bottomLeadingRadius: leading,
                            bottomTrailingRadius: trailing, topTrailingRadius: trailing
                        )
                    )
            }
        }
        .frame(width: width, height: height)
    }
}

extension PieceTile {
    init(piece: Piece, size: CGFloat = 50, radius: CGFloat = Radius.tile) {
        self.init(pieces: [piece], width: size, height: size, pieceSize: size * 0.88, radius: radius)
    }
}

extension PieceStyle {
    func imageName(for piece: Piece) -> String {
        let folder = switch self {
        case .soft: "Soft"
        case .classic: "Classic"
        }
        return "Pieces/\(folder)/\(piece.side.code)\(piece.kind.code.uppercased())"
    }
}
