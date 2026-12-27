@preconcurrency import EndgameCore
import SwiftUI

/// Colours the squares that premoves leave and reach. Belongs under the pieces.
struct PremoveSquares: View {
    let content: BoardContent
    let marks: PremoveMarks
    let geometry: BoardGeometry

    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            if content.isPremoving, let selected = content.selected, marks.target(at: selected) == nil {
                tint(selected).position(geometry.center(of: selected)).transition(.opacity)
            }
            ForEach(marks.starts, id: \.index) { square in
                // The last move and a check stay visible inside the edge.
                PremoveEdge(size: geometry.square)
                    .background { if !isMarked(square) { tint(square) } }
                    .position(geometry.center(of: square))
                    .transition(.opacity)
            }
            ForEach(marks.targets, id: \.square.index) { target in
                PremoveEdge(size: geometry.square)
                    .background { tint(target.square) }
                    .position(geometry.center(of: target.square))
                    .transition(.opacity)
            }
        }
        .animation(Motion.change, value: marks)
        .animation(Motion.change, value: content.selected)
    }

    private func isMarked(_ square: Square) -> Bool {
        content.lastMove?.from == square || content.lastMove?.to == square || content.checkedKing == square
    }

    private func tint(_ square: Square) -> some View {
        Rectangle()
            .fill(square.isLight ? palette.board.lightSquarePremoved : palette.board.darkSquarePremoved)
            .frame(width: geometry.square, height: geometry.square)
    }
}

private struct PremoveEdge: View {
    let size: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        let width = size * 0.041
        // Six dashes to a side, with one around each corner.
        let period = (size - width) / 6
        let style = StrokeStyle(lineWidth: width, dash: [period * 0.6, period * 0.4], dashPhase: period * 0.3)
        Rectangle()
            .strokeBorder(palette.board.premove, style: style)
            .frame(width: size, height: size)
    }
}

/// The pieces as the premoves will leave them, faded, with the order of the premoves. Belongs over the pieces.
struct PremovePieces: View {
    let content: BoardContent
    let marks: PremoveMarks
    let geometry: BoardGeometry

    var body: some View {
        ZStack {
            ForEach(marks.targets, id: \.square.index) { target in
                ZStack {
                    if let ghost = target.ghost {
                        PieceImage(piece: ghost)
                            .frame(width: side(of: target), height: side(of: target))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment(of: target))
                            .opacity(target.isShared || target.square == content.selected ? 0.85 : 0.55)
                            .transition(.opacity)
                    }
                    if content.premoves.count > 1 {
                        PremoveBadge(numbers: target.arrivals.map(\.number), size: geometry.square)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .transition(.opacity)
                    }
                }
                .frame(width: geometry.square, height: geometry.square)
                .position(geometry.center(of: target.square))
                .transition(.opacity)
            }
        }
        .animation(Motion.change, value: marks)
        .animation(Motion.change, value: content.selected)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func side(of target: PremoveMarks.Target) -> CGFloat { geometry.square * (target.isShared ? 0.47 : 0.9) }

    private func alignment(of target: PremoveMarks.Target) -> Alignment { target.isShared ? .bottomTrailing : .center }
}

/// The places in the queue of the premoves that reach a square, such as `2` or `1, 3`.
private struct PremoveBadge: View {
    let numbers: [Int]
    let size: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        Text(numbers.map(String.init).joined(separator: ", "))
            .font(.custom(FigtreeWeight.extraBold.fontName, fixedSize: size * 0.246))
            .foregroundStyle(palette.board.onPremove)
            .contentTransition(.opacity)
            .fixedSize()
            .padding(.horizontal, size * 0.1)
            .frame(minWidth: size * 0.37, minHeight: size * 0.37)
            .background(palette.board.premove, in: .capsule)
            .padding(size * 0.041)
    }
}
