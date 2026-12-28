import SwiftUI

/// A link between paragraphs, which opens in another app.
struct TextLink: View {
    private let title: String
    private let destination: URL
    private let reach: CGFloat
    @Environment(\.palette) private var palette

    /// - Parameter reach: How far from its words a finger still hits the link. The usual distance ends at the words of
    ///   another link above or below, where paragraphs are `Spacing.medium` apart.
    init(_ title: String, destination: URL, reach: CGFloat = Spacing.medium) {
        self.title = title
        self.destination = destination
        self.reach = reach
    }

    var body: some View {
        Link(destination: destination) {
            Text(title)
                .textStyle(.label)
                .underline()
                .foregroundStyle(palette.accent)
                .multilineTextAlignment(.leading)
                // Touches outside of the label do not count, whatever its content shape. So the label is larger than
                // the words, and what is around the link does not notice.
                .padding(reach)
                .contentShape(.rect)
        }
        .padding(-reach)
    }
}
