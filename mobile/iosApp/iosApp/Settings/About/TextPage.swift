import SwiftUI

/// Something to read, such as a licence.
struct TextPage: View {
    enum Block {
        case heading(String)
        case text(String)
        case link(String, URL)
        case file(BundledText)
    }

    let title: String
    let blocks: [Block]
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollingPage(title: title) {
            // Licences are long, so only what shows is laid out.
            LazyVStack(alignment: .leading, spacing: Spacing.medium) {
                ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                    switch block {
                    case .heading(let words): heading(words)
                    case .text(let words): text(words)
                    case .link(let words, let url): link(words, url)
                    case .file(let file):
                        ForEach(Array(file.paragraphs.enumerated()), id: \.offset) { _, paragraph in
                            if paragraph.isHeading { heading(paragraph.text) } else { text(paragraph.text) }
                        }
                    }
                }
            }
            .textSelection(.enabled)
        }
    }

    private func heading(_ words: String) -> some View {
        Text(words)
            .textStyle(.cardTitle)
            .foregroundStyle(palette.ink)
            .padding(.top, Spacing.small)
            .accessibilityAddTraits(.isHeader)
    }

    private func text(_ words: String) -> some View {
        Text(verbatim: words)
            .textStyle(.detail)
            .lineSpacing(3)
            .foregroundStyle(palette.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func link(_ words: String, _ url: URL) -> some View {
        Link(destination: url) {
            Text(words)
                .textStyle(.label)
                .underline()
                .foregroundStyle(palette.accent)
                .multilineTextAlignment(.leading)
                // Easier to hit than it looks.
                .contentShape(.rect.inset(by: -12))
        }
    }
}
