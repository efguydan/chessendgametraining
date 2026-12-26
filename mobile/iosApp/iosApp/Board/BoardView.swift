@preconcurrency import EndgameCore
import SwiftUI

/// A chess board to play on, by tapping, dragging or VoiceOver.
struct BoardView: View {
    let content: BoardContent
    /// Tells a surrounding scroll view to keep still.
    var onTouch: (Bool) -> Void = { _ in }
    let onAction: (BoardAction) -> Void

    @State private var touch: BoardTouch?
    /// Resets by itself when the system takes the touch away.
    @GestureState private var isTouching = false

    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            let geometry = BoardGeometry(
                side: min(proxy.size.width, proxy.size.height), isFlipped: content.isFlipped
            )
            ZStack {
                BoardSurface(content: content, geometry: geometry, hovered: hovered(in: geometry))
                    .animation(Motion.change, value: content.isFlipped)
                BoardPieces(content: content, geometry: geometry, touch: touch)
                hintArrow(in: geometry)
            }
            .frame(width: geometry.side, height: geometry.side)
            .contentShape(.rect)
            .gesture(play(in: geometry))
            .overlay { BoardAccessibility(content: content, geometry: geometry, onAction: onAction) }
            .overlay {
                if let promotion = content.promotion {
                    PromotionPicker(promotion: promotion, geometry: geometry, onAction: onAction)
                        .transition(.opacity)
                }
            }
            .animation(Motion.change, value: content.promotion)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .aspectRatio(1, contentMode: .fit)
        .onChange(of: isTouching) { _, isTouching in
            onTouch(isTouching)
            // The gesture's own end comes first, so anything left here was cancelled.
            if !isTouching, touch != nil { withAnimation(Motion.move) { touch = nil } }
        }
    }

    private func hintArrow(in geometry: BoardGeometry) -> some View {
        ZStack {
            if let hint = content.hint {
                HintArrow(move: hint, geometry: geometry)
                    .fill(palette.board.hint)
                    .opacity(0.92)
                    .id(hint.uci)
                    .transition(.opacity)
            }
        }
        .animation(Motion.change, value: content.hint)
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func hovered(in geometry: BoardGeometry) -> Square? {
        guard let touch, touch.isDragging else { return nil }
        return geometry.square(at: touch.location)
    }

    private func play(in geometry: BoardGeometry) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged { value in
                if touch == nil { begin(at: value.startLocation, in: geometry) }
                guard var current = touch, content.canPickUp(current.origin) else { return }
                current.location = value.location
                current.isDragging = current.isDragging
                    || hypot(value.translation.width, value.translation.height) > geometry.square * 0.15
                touch = current
            }
            .onEnded { value in
                guard let ended = touch else { return }
                touch = nil
                guard let action = ended.action(endingOn: geometry.square(at: value.location)) else { return }
                if ended.isDragging { withAnimation(Motion.move) { onAction(action) } } else { onAction(action) }
            }
    }

    /// Chooses a piece as soon as it is touched, so its moves show before the finger lifts.
    private func begin(at location: CGPoint, in geometry: BoardGeometry) {
        guard let origin = geometry.square(at: location) else { return }
        let selects = content.canPickUp(origin) && content.selected != origin
        touch = BoardTouch(origin: origin, location: location, didSelect: selects)
        if selects { onAction(.tap(origin)) }
    }
}

struct BoardTouch: Equatable {
    let origin: Square
    var location: CGPoint
    var didSelect: Bool
    var isDragging = false

    /// What the player did by lifting the finger on `square`, which is `nil` outside the board. A finger that slid
    /// off the square it touched did nothing, unless it dragged a piece.
    func action(endingOn square: Square?) -> BoardAction? {
        if isDragging { return .drop(from: origin, to: square) }
        return didSelect || square != origin ? nil : .tap(origin)
    }
}

private struct BoardPieces: View {
    let content: BoardContent
    let geometry: BoardGeometry
    let touch: BoardTouch?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(content.sprites, id: \.id) { sprite in
                let isHeld = touch?.isDragging == true && touch?.origin == sprite.square
                PieceOnBoard(piece: sprite.piece, size: geometry.square, isHeld: isHeld)
                    .position(place(of: sprite, isHeld: isHeld))
                    // With Reduce Motion a piece fades out of one square and into the next instead of sliding.
                    .id(reduceMotion ? Int(sprite.square.index) : -1)
                    .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(Motion.capture)))
                    .zIndex(isHeld ? 1_000_000 : Double(sprite.lastMoved))
            }
        }
        .animation(Motion.move, value: content.sprites)
        .animation(Motion.move, value: content.promotion)
        .animation(Motion.move, value: geometry.isFlipped)
        .allowsHitTesting(false)
    }

    private func place(of sprite: PieceSprite, isHeld: Bool) -> CGPoint {
        if isHeld, let touch {
            // Above the finger, where it can be seen.
            return CGPoint(x: touch.location.x, y: touch.location.y - geometry.square * 0.7)
        }
        if let promotion = content.promotion, promotion.from == sprite.square {
            return geometry.center(of: promotion.to)
        }
        return geometry.center(of: sprite.square)
    }
}

private struct PieceOnBoard: View {
    let piece: Piece
    let size: CGFloat
    let isHeld: Bool

    var body: some View {
        ZStack {
            PieceImage(piece: piece)
                .id("\(piece.side.code)\(piece.kind.code)")
                .transition(.opacity)
        }
        .frame(width: size * 0.9, height: size * 0.9)
        .scaleEffect(isHeld ? 1.7 : 1)
        .animation(Motion.press, value: isHeld)
    }
}
