import SwiftUI

/// The app's icon and name on one side of the navigation bar, and the settings on the other.
struct HomeToolbar: ToolbarContent {
    static let appName = "Endgames"

    let onSettings: () -> Void

    var body: some ToolbarContent {
        if #available(iOS 26, *) {
            // On the bar itself rather than on glass, because it is not a button.
            brand.sharedBackgroundVisibility(.hidden)
        } else {
            brand
        }
        // The screen has a title, for the back button's menu, but the name already stands beside the icon.
        ToolbarItem(placement: .principal) {
            Color.clear.frame(width: 1, height: 1).accessibilityHidden(true)
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("Settings", systemImage: "slider.horizontal.3", action: onSettings)
        }
    }

    private var brand: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) { Brand() }
    }
}

private struct Brand: View {
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 9) {
            AppMark(size: 30)
            Text(HomeToolbar.appName)
                .textStyle(.appTitle)
                .foregroundStyle(palette.ink)
        }
        .fixedSize()
        // The bar does not grow with the text.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}
