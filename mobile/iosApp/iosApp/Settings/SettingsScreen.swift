@preconcurrency import EndgameCore
import SwiftUI

/// How the app looks, plays and syncs, and the ways into tips and About.
struct SettingsScreen: View {
    @State private var model: SettingsViewModel
    @State private var tips: TipsViewModel
    @State private var isTipping = false
    @State private var showsAbout = false
    @State private var isConfirmingReset = false

    init(services: AppServices) {
        _model = State(initialValue: SettingsViewModel(services: services))
        _tips = State(initialValue: TipsViewModel(shop: services.tipShop, feedback: services.feedback))
    }

    var body: some View {
        ScrollingPage(title: "Settings") {
            LookSettings(appearance: model.state.appearance, onAction: model.send)
            PracticeSettingsGroup(practice: model.state.practice, onAction: model.send)
            feedback
            progress
            support
        }
        .animation(Motion.change, value: model.state)
        .animation(Motion.change, value: tips.canTip)
        .task { await model.observe() }
        .task { await tips.load() }
        .sheet(isPresented: $isTipping, onDismiss: tips.reset) { TipsSheet(model: tips) }
        .navigationDestination(isPresented: $showsAbout) { AboutScreen() }
    }

    private var feedback: some View {
        RowGroup {
            SwitchRow(
                title: "Sounds", detail: "Silent when your device is",
                isOn: Binding(get: { model.state.playsSounds }, set: { model.send(.sounds($0)) })
            )
            // iPads cannot tap back.
            if UIDevice.current.userInterfaceIdiom == .phone {
                RowDivider()
                SwitchRow(
                    title: "Haptics", detail: "Feel moves, captures and checks",
                    isOn: Binding(get: { model.state.playsHaptics }, set: { model.send(.haptics($0)) })
                )
            }
        }
    }

    private var progress: some View {
        RowGroup {
            SwitchRow(
                title: "iCloud sync", detail: model.state.syncDetail,
                isOn: Binding(get: { model.state.syncsProgress }, set: { model.send(.sync($0)) })
            )
            RowDivider()
            Button { isConfirmingReset = true } label: {
                RowText(title: "Reset progress", detail: model.state.progressDetail, isDestructive: true)
                    .padding(.horizontal, RowMetrics.margin)
                    .padding(.vertical, 9)
                    .frame(minHeight: 66)
                    .contentShape(.rect)
            }
            .buttonStyle(PressStyle())
            .confirmationDialog("Reset progress?", isPresented: $isConfirmingReset, titleVisibility: .visible) {
                Button("Reset progress", role: .destructive) { model.send(.resetProgress) }
            } message: {
                Text(model.state.resetWarning)
            }
        }
    }

    private var support: some View {
        RowGroup {
            if tips.canTip {
                SupportRow(detail: tips.supportDetail) { isTipping = true }
                    .transition(.opacity)
                RowDivider()
            }
            LinkRow(title: "About") { showsAbout = true }
        }
    }
}

/// Theme, appearance and pieces, each shown as it looks.
private struct LookSettings: View {
    let appearance: AppearanceSettings
    let onAction: (SettingsAction) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            GroupTitle("Theme")
            // Two by two when the names need the width.
            TileGrid(columns: dynamicTypeSize.isAccessibilitySize ? 2 : 4) {
                ForEach(AppTheme.allCases, id: \.self) { theme in
                    PictureChoice(title: theme.name, isChosen: theme == appearance.theme) {
                        onAction(.theme(theme))
                    } picture: {
                        ThemePicture(palette: theme.palette(for: colorScheme))
                    }
                }
            }
        }
        VStack(alignment: .leading, spacing: Spacing.small) {
            GroupTitle("Appearance")
            SegmentedChoice(
                name: "Appearance", options: AppearanceMode.allCases.map { ($0, $0.name) }, selection: appearance.mode
            ) { onAction(.mode($0)) }
        }
        VStack(alignment: .leading, spacing: Spacing.small) {
            GroupTitle("Pieces")
            HStack(spacing: Spacing.small) {
                ForEach(PieceStyle.allCases, id: \.self) { style in
                    PictureChoice(title: style.name, isChosen: style == appearance.pieces) {
                        onAction(.pieces(style))
                    } picture: {
                        PiecesPicture().environment(\.pieceStyle, style)
                    }
                }
            }
        }
    }
}

/// A corner of the board on the theme's background.
private struct ThemePicture: View {
    let palette: Palette

    var body: some View {
        Canvas { context, size in
            // Four ranks, and as many files as keep the squares close to square.
            let files = max(4, Int((size.width / size.height * 4).rounded()))
            let square = CGSize(width: size.width / CGFloat(files), height: size.height / 4)
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(palette.board.lightSquare))
            for rank in 0..<4 {
                for file in 0..<files where (rank + file) % 2 == 1 {
                    let origin = CGPoint(x: CGFloat(file) * square.width, y: CGFloat(rank) * square.height)
                    context.fill(Path(CGRect(origin: origin, size: square)), with: .color(palette.board.darkSquare))
                }
            }
        }
        .clipShape(.rect(cornerRadius: 7))
        .frame(height: 60)
        .padding(9)
        .background(palette.surround)
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(palette.controlEdge) }
    }
}

private struct PiecesPicture: View {
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            square(Piece(kind: .knight, side: .white), on: palette.board.darkSquare)
            square(Piece(kind: .queen, side: .black), on: palette.board.lightSquare)
        }
        .frame(height: 60)
    }

    private func square(_ piece: Piece, on color: Color) -> some View {
        PieceImage(piece: piece)
            .frame(width: 54, height: 54)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(color)
    }
}

/// What the opponent does, and what the app does for the player.
private struct PracticeSettingsGroup: View {
    let practice: PracticeSettings
    let onAction: (SettingsAction) -> Void

    var body: some View {
        let strength = OpponentStrength(practice)
        RowGroup(title: "Practice") {
            ChoiceRow(
                title: "Opponent strength", detail: strength.meaning,
                options: OpponentStrength.allCases.map { ($0, $0.name) }, selection: strength
            ) { onAction(.strength($0)) }
            RowDivider()
            SwitchRow(
                title: "Premoves", detail: "Move while the opponent is thinking",
                isOn: Binding(get: { practice.allowsPremoves }, set: { onAction(.premoves($0)) })
            )
            RowDivider()
            SwitchRow(
                title: "Tablebase", detail: "Perfect replies with 7 pieces or fewer, when online",
                isOn: Binding(get: { practice.useTablebase }, set: { onAction(.tablebase($0)) })
            )
            RowDivider()
            SwitchRow(
                title: "Show moves to mate", detail: "See the fastest win before you start",
                isOn: Binding(get: { practice.showsMovesToMate }, set: { onAction(.movesToMate($0)) })
            )
            RowDivider()
            ChoiceRow(
                title: "Easy wins", detail: "Once only a king is left",
                options: TrivialPositions.allCases.map { ($0, $0.name) }, selection: practice.trivialPositions
            ) { onAction(.easyWins($0)) }
            RowDivider()
            SwitchRow(
                title: "Draw by repetition", detail: "The game ends when a position comes up three times",
                isOn: Binding(get: { practice.countsRepetition }, set: { onAction(.repetition($0)) })
            )
        }
    }
}

/// A row with its choices below it.
private struct ChoiceRow<Value: Hashable>: View {
    let title: String
    let detail: String
    let options: [(value: Value, title: String)]
    let selection: Value
    let onSelect: (Value) -> Void

    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.small) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    name.lineLimit(1)
                    Spacer(minLength: 6)
                    meaning.lineLimit(1)
                }
                VStack(alignment: .leading, spacing: 1) {
                    name
                    meaning
                }
            }
            .accessibilityElement(children: .combine)
            SegmentedChoice(
                name: title, options: options, selection: selection, place: .card, onSelect: onSelect
            )
        }
        .padding(.horizontal, RowMetrics.margin)
        .padding(.top, 11)
        .padding(.bottom, 9)
    }

    private var name: some View {
        Text(title).textStyle(.cardTitle).foregroundStyle(palette.ink)
    }

    private var meaning: some View {
        Text(detail).textStyle(.note).foregroundStyle(palette.inkSecondary).contentTransition(.opacity)
    }
}

private struct SupportRow: View {
    let detail: String
    let onTip: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Spacing.medium) {
            RowText(title: "Support the app", detail: detail)
            Button(action: onTip) {
                Text("Tip")
                    .textStyle(.action)
                    .foregroundStyle(palette.onAccent)
                    .padding(.horizontal, 18)
                    .frame(minHeight: ControlSize.touch)
                    .background(palette.accent, in: .rect(cornerRadius: Radius.button))
                    .contentShape(.rect)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Leave a tip")
        }
        .padding(.horizontal, RowMetrics.margin)
        .padding(.vertical, 9)
        .frame(minHeight: 66)
    }
}
