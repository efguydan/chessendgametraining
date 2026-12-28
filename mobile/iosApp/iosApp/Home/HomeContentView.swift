@preconcurrency import EndgameCore
import SwiftUI

/// Home as a function of its state.
struct HomeContentView: View {
    let state: HomeScreenState
    let onAction: (HomeAction) -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        GeometryReader { proxy in
            let arrangement = HomeArrangement(proxy.size, hasLargeText: dynamicTypeSize.isAccessibilitySize)
            ScrollView {
                HomeLayout(arrangement: arrangement) {
                    NextPositionCard(next: state.next, arrangement: arrangement) { onAction(.openNext) }
                    LessonsCard(lessons: state.lessons, arrangement: arrangement) { onAction(.openLessons) }
                    categories(arrangement)
                    puzzles(arrangement)
                }
                .padding(.horizontal, arrangement.margin)
                .padding(.top, Spacing.small)
                .padding(.bottom, Spacing.extraLarge)
            }
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(HomeToolbar.appName)
        .toolbar { HomeToolbar { onAction(.settings) } }
    }

    private func categories(_ arrangement: HomeArrangement) -> some View {
        // Very large text needs the room.
        let columns = dynamicTypeSize.isAccessibilitySize
            ? arrangement.categoryColumns / 2 : arrangement.categoryColumns
        return VStack(spacing: 0) {
            // Side by side, or below each other when the text is too large for that.
            ViewThatFits(in: .horizontal) {
                HStack {
                    SectionTitle("By piece")
                    Spacer()
                    RandomButton { onAction(.random) }
                }
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle("By piece")
                    RandomButton { onAction(.random) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, Spacing.large)
            }
            .lineLimit(1)
            .frame(minHeight: 54)
            TileGrid(columns: columns) {
                ForEach(state.categories) { category in
                    CategoryCard(category: category, arrangement: arrangement) { onAction(.openCategory(category.id)) }
                }
            }
        }
    }

    private func puzzles(_ arrangement: HomeArrangement) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize ? 5 : arrangement.puzzleColumns
        return VStack(alignment: .leading, spacing: 0) {
            SectionTitle("Mate in")
                .padding(.top, Spacing.large)
                .padding(.bottom, Spacing.small)
            TileGrid(columns: columns) {
                ForEach(state.puzzles, id: \.self) { moves in
                    PuzzleButton(moves: moves) { onAction(.puzzle(mateIn: moves)) }
                }
            }
        }
    }
}

/// The position to go on with, or to start with. All of it is one button.
private struct NextPositionCard: View {
    let next: NextPosition
    let arrangement: HomeArrangement
    let onOpen: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isStacked: Bool { arrangement.hasTwoSides || dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14)) : AnyLayout(HStackLayout(spacing: 14))
        Button(action: onOpen) {
            layout {
                StillBoard(content: next.board)
                    .clipShape(.rect(cornerRadius: Radius.thumbnail))
                    .frame(width: arrangement.boardSide)
                VStack(alignment: .leading, spacing: 0) {
                    Text(next.title)
                        .textStyle(arrangement == .phone || arrangement == .low ? .cardTitle : .goal)
                        .foregroundStyle(palette.ink)
                    Text(next.detail)
                        .textStyle(arrangement == .phone || arrangement == .low ? .detail : .body)
                        .foregroundStyle(palette.inkSecondary)
                    Spacer(minLength: Spacing.medium)
                    PrimaryLabel(title: next.action, textStyle: .screenTitle, minHeight: ControlSize.cardAction)
                        .frame(maxWidth: arrangement == .tall ? 320 : .infinity)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .contentTransition(.opacity)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(Spacing.medium)
            .background(palette.card, in: .rect(cornerRadius: Radius.largeCard))
            .contentShape(.rect(cornerRadius: Radius.largeCard))
        }
        .buttonStyle(PressStyle())
        .animation(Motion.change, value: next)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(BrowsePresentation.spoken(next))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpen)
    }
}

/// The way to the lessons, with how many are finished.
private struct LessonsCard: View {
    let lessons: LessonsSummary
    let arrangement: HomeArrangement
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var isSmall: Bool { arrangement.hasSmallCards }

    var body: some View {
        // Very large text needs the width.
        let heading = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Spacing.small))
        Button(action: action) {
            VStack(spacing: isSmall ? 9 : Spacing.medium) {
                HStack(spacing: isSmall ? 10 : 14) {
                    PieceTile(
                        pieces: [Piece(kind: .king, side: .white), Piece(kind: .king, side: .black)],
                        width: isSmall ? 54 : 92, height: isSmall ? 46 : 64, pieceSize: isSmall ? 27 : 42
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        heading {
                            Text("Lessons")
                                .textStyle(isSmall ? .cardTitle : .sectionTitle)
                                .foregroundStyle(palette.ink)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Text("\(lessons.finished) of \(lessons.total)")
                                .textStyle(isSmall ? .caption : .detail)
                                .foregroundStyle(palette.inkSecondary)
                                .contentTransition(.opacity)
                                .animation(Motion.progress, value: lessons.finished)
                        }
                        Text(LessonPresentation.subject)
                            .textStyle(.detail)
                            .foregroundStyle(palette.inkSecondary)
                    }
                    .multilineTextAlignment(.leading)
                }
                ProgressBar(fraction: lessons.fraction)
            }
            .padding(Spacing.medium)
            .background(palette.card, in: .rect(cornerRadius: Radius.largeCard))
            .contentShape(.rect(cornerRadius: Radius.largeCard))
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LessonPresentation.spoken(lessons))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }
}

private struct RandomButton: View {
    let action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: "shuffle").fontWeight(.bold)
                Text("Random")
            }
            .textStyle(.action)
            .foregroundStyle(palette.accent)
            .frame(minHeight: ControlSize.touch)
            .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Random position")
    }
}

private struct CategoryCard: View {
    let category: CategorySummary
    let arrangement: HomeArrangement
    let action: () -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        let layout = arrangement == .tall
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
            : AnyLayout(HStackLayout(spacing: arrangement == .wide ? Spacing.medium : Spacing.small))
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                layout {
                    tile
                    VStack(alignment: .leading, spacing: 1) {
                        // Breaks after "and" where it has to break.
                        Text(category.name.replacingOccurrences(of: " and", with: "\u{a0}and"))
                            .textStyle(arrangement.hasSmallCards ? .rowTitle : .sectionTitle)
                            .foregroundStyle(palette.ink)
                        Text("\(category.solved) of \(category.total)")
                            .textStyle(arrangement.hasSmallCards ? .caption : .detail)
                            .foregroundStyle(palette.inkSecondary)
                            .contentTransition(.opacity)
                            .animation(Motion.progress, value: category.solved)
                    }
                    .multilineTextAlignment(.leading)
                    // The column offers each part the same height, which is too little for a name of two lines.
                    .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Spacing.small)
                ProgressBar(fraction: category.fraction)
            }
            .padding(Spacing.medium)
            .frame(maxWidth: .infinity, minHeight: 88, maxHeight: .infinity, alignment: .leading)
            .background(palette.card, in: .rect(cornerRadius: Radius.card))
            .contentShape(.rect(cornerRadius: Radius.card))
        }
        .buttonStyle(PressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(BrowsePresentation.spoken(category))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }

    private var tile: some View {
        let isPair = category.pieces.count > 1
        return switch arrangement {
        case .phone, .low, .wideAndLow:
            PieceTile(pieces: category.pieces, width: 54, height: 46, pieceSize: isPair ? 27 : 40)
        case .tall:
            PieceTile(pieces: category.pieces, width: nil, height: 88, pieceSize: isPair ? 66 : 76)
        case .wide:
            PieceTile(pieces: category.pieces, width: 116, height: 92, pieceSize: isPair ? 54 : 78)
        }
    }
}

private struct PuzzleButton: View {
    let moves: Int
    let action: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: action) {
            Text("\(moves)")
                .textStyle(.number)
                .foregroundStyle(palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, Spacing.tight)
                .frame(maxWidth: .infinity, minHeight: 48, maxHeight: .infinity)
                .background(palette.inset, in: .rect(cornerRadius: Radius.number))
                .contentShape(.rect)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Puzzle, mate in \(moves)")
    }
}
