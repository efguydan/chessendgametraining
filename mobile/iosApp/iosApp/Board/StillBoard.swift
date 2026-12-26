@preconcurrency import EndgameCore
import SwiftUI

/// A position to look at, not to play. The view around it says what it shows.
struct StillBoard: View {
    let content: BoardContent
    var showsCoordinates = false

    var body: some View {
        GeometryReader { proxy in
            let geometry = BoardGeometry(side: proxy.size.width, isFlipped: content.isFlipped)
            ZStack {
                BoardSurface(
                    content: content, geometry: geometry,
                    premoves: PremoveMarks(content.premoves, on: content.position), showsCoordinates: showsCoordinates
                )
                ForEach(content.sprites) { sprite in
                    PieceImage(piece: sprite.piece)
                        .frame(width: geometry.square * 0.9, height: geometry.square * 0.9)
                        .position(geometry.center(of: sprite.square))
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
