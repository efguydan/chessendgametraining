import SwiftUI

/// The typical mistake, set apart from the text around it.
struct MistakeCard: View {
    let mistake: LessonMistake

    @Environment(\.palette) private var palette

    var body: some View {
        TextBesideIcon(systemImage: "exclamationmark.triangle", color: palette.missed) {
            StrongStart(start: mistake.start, rest: mistake.rest)
                .lineSpacing(3)
                .foregroundStyle(palette.ink)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.card, in: .rect(cornerRadius: Radius.group))
    }
}

/// A paragraph whose first words stand out.
struct StrongStart: View {
    let start: String
    let rest: String

    @Environment(\.legibilityWeight) private var legibilityWeight

    var body: some View {
        let start = Text(start).font(TextStyle.strongBody.font(isBold: legibilityWeight == .bold))
        Text("\(start)\(rest)").textStyle(.body)
    }
}
