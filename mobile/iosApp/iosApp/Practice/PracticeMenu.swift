@preconcurrency import EndgameCore
import SwiftUI

/// Everything that is needed less often than the buttons on the screen.
struct PracticeMenu: View {
    let state: PracticeScreenState
    /// The result shows in a sheet.
    let isBehindSheet: Bool
    let onAction: (PracticeAction) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.pieceStyle) private var pieceStyle
    @Environment(\.openURL) private var openURL

    var body: some View {
        Menu {
            Section {
                Button("Next position", systemImage: "arrow.right") { onAction(.nextPosition) }
                    .disabled(!state.hasNext)
                Button("Previous position", systemImage: "arrow.left") { onAction(.previousPosition) }
                    .disabled(!state.hasPrevious)
                // It would leave a lesson.
                if !state.isInLesson {
                    Button("Random position", systemImage: "shuffle") { onAction(.randomPosition) }
                }
            }
            Section {
                Toggle(isOn: Binding(get: { state.isManual }, set: { onAction(.setManual($0)) })) {
                    Label("Move both sides", systemImage: "arrow.up.arrow.down")
                }
                Button("Flip board", systemImage: "arrow.triangle.2.circlepath") { onAction(.flipBoard) }
            }
            Section {
                Button("Copy position", systemImage: "doc.on.doc") { onAction(.copyPosition) }
                Button("Copy moves", systemImage: "list.number") { onAction(.copyMoves) }
                    .disabled(state.currentMove == nil)
                if isBehindSheet {
                    Button("Share board image", systemImage: "square.and.arrow.up") {
                        UIApplication.shared.share(picture, title: pictureTitle)
                    }
                } else {
                    ShareLink(item: picture, preview: SharePreview(pictureTitle, image: picture)) {
                        Label("Share board image", systemImage: "square.and.arrow.up")
                    }
                }
                if let url = state.analysisURL {
                    Button("Analyse on Lichess", systemImage: "magnifyingglass") { openURL(url) }
                }
            }
            if state.hasApproach {
                Section {
                    Button(ApproachPresentation.title, systemImage: "book") { onAction(.openApproach) }
                        .disabled(!state.canOpenApproach)
                }
            }
        } label: {
            Label("More options", systemImage: "ellipsis")
        }
    }

    private var pictureTitle: String { "\(state.title). \(state.goal)" }

    /// The position without the player's selection or a hint.
    private var picture: BoardPicture {
        BoardPicture(
            content: BoardContent(
                still: state.board.position, isFlipped: state.board.isFlipped, lastMove: state.board.lastMove
            ),
            palette: palette, pieceStyle: pieceStyle
        )
    }
}
