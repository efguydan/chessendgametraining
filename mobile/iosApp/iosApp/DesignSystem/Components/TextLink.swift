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
        Link(destination: destination) { label }
            // What is around the link does not notice that the label is larger than the words.
            .padding(-reach)
            // A paragraph below it would take the touches, if its text can be selected.
            .zIndex(1)
    }

    /// What reacts to a finger. Touches outside of the label do not count, whatever its content shape, so it is larger
    /// than the words.
    var label: some View {
        Text(title)
            .textStyle(.label)
            .underline()
            .foregroundStyle(palette.accent)
            .multilineTextAlignment(.leading)
            .padding(reach)
            .contentShape(.rect)
    }
}
