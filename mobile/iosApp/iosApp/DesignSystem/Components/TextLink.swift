import SwiftUI

/// A link between paragraphs, which opens in another app.
struct TextLink: View {
    private let title: String
    private let destination: URL
    @Environment(\.palette) private var palette

    init(_ title: String, destination: URL) {
        self.title = title
        self.destination = destination
    }

    var body: some View {
        Link(destination: destination) {
            Text(title)
                .textStyle(.label)
                .underline()
                .foregroundStyle(palette.accent)
                .multilineTextAlignment(.leading)
                // Easier to hit than it looks.
                .contentShape(.rect.inset(by: -12))
        }
    }
}
