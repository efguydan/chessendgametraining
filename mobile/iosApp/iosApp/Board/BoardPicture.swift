@preconcurrency import EndgameCore
import SwiftUI
import UniformTypeIdentifiers

/// A picture of a position, drawn when the player shares it.
struct BoardPicture: Transferable {
    let content: BoardContent
    let palette: Palette
    let pieceStyle: PieceStyle

    nonisolated static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { picture in
            guard let data = await picture.pngData() else { throw CocoaError(.fileWriteUnknown) }
            return data
        }
        .suggestedFileName("Chess position.png")
    }

    @MainActor func pngData(side: CGFloat = 600, scale: CGFloat = 2) -> Data? {
        let renderer = ImageRenderer(
            content: StillBoard(content: content, showsCoordinates: true)
                .frame(width: side, height: side)
                .environment(\.palette, palette)
                .environment(\.pieceStyle, pieceStyle)
        )
        renderer.scale = scale
        return renderer.uiImage?.pngData()
    }
}
