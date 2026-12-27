import SwiftUI

/// A page of rows and text that scrolls under its title.
struct ScrollingPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.medium) { content }
                // Lines stay short enough to read on an iPad.
                .frame(maxWidth: 600, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.large)
                .padding(.top, Spacing.large)
                .padding(.bottom, 40)
        }
        .background(palette.surround.ignoresSafeArea())
        .barTitle(title)
    }
}
