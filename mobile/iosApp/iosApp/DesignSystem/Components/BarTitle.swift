import SwiftUI

extension View {
    /// The title of a screen in the system's navigation bar, in the app's font and the theme's colours.
    func barTitle(_ title: String, subtitle: String? = nil) -> some View {
        modifier(BarTitle(title: title, subtitle: subtitle))
    }
}

private struct BarTitle: ViewModifier {
    let title: String
    let subtitle: String?

    @Environment(\.palette) private var palette
    @Environment(\.legibilityWeight) private var legibilityWeight
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        subtitled(content)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .background {
                BarLook(look: .init(palette: palette, isBold: legibilityWeight == .bold, textSize: dynamicTypeSize))
                    .accessibilityHidden(true)
            }
    }

    @ViewBuilder private func subtitled(_ content: Content) -> some View {
        if let subtitle {
            if #available(iOS 26, *) {
                content.navigationSubtitle(subtitle)
            } else {
                content.toolbar {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 0) {
                            Text(title).textStyle(.screenTitle).foregroundStyle(palette.ink)
                            Text(subtitle).textStyle(.caption).foregroundStyle(palette.inkSecondary)
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        // The bar does not grow with the text.
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isHeader)
                    }
                }
            }
        } else {
            content
        }
    }
}

/// Reaches the navigation bar that the screen is in, because SwiftUI cannot set the font of a title.
///
/// Every screen does this for itself, so it works whichever screen the app starts with. They share one bar and ask
/// for the same look.
private struct BarLook: UIViewControllerRepresentable {
    struct Look: Equatable {
        let palette: Palette
        let isBold: Bool
        /// The fonts follow the system by themselves, but only once they are set again.
        let textSize: DynamicTypeSize
    }

    let look: Look

    func makeUIViewController(context: Context) -> Controller { Controller(look: look) }

    func updateUIViewController(_ controller: Controller, context: Context) { controller.look = look }

    final class Controller: UIViewController {
        var look: Look {
            didSet { if look != oldValue { apply() } }
        }

        init(look: Look) {
            self.look = look
            super.init(nibName: nil, bundle: nil)
        }

        @available(*, unavailable) required init?(coder: NSCoder) { fatalError("Not made from a storyboard") }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            apply()
        }

        private func apply() {
            guard let bar = navigationController?.navigationBar else { return }
            let standard = UINavigationBarAppearance()
            standard.configureWithDefaultBackground()
            if #unavailable(iOS 26) {
                // The blur alone is grey, whatever the theme.
                standard.backgroundColor = UIColor(look.palette.surround).withAlphaComponent(0.8)
            }
            let atTop = UINavigationBarAppearance()
            atTop.configureWithTransparentBackground()
            for appearance in [standard, atTop] {
                appearance.titleTextAttributes = attributes(.screenTitle, growingLike: .headline, upTo: 20)
                if #available(iOS 26, *) {
                    appearance.subtitleTextAttributes = attributes(
                        .caption, growingLike: .footnote, upTo: 16, color: look.palette.inkSecondary
                    )
                }
            }
            bar.standardAppearance = standard
            bar.compactAppearance = standard
            bar.scrollEdgeAppearance = atTop
            bar.compactScrollEdgeAppearance = atTop
        }

        private func attributes(
            _ style: TextStyle, growingLike other: UIFont.TextStyle, upTo maximum: CGFloat, color: Color? = nil
        ) -> [NSAttributedString.Key: Any] {
            [
                .font: style.uiFont(growingLike: other, isBold: look.isBold, upTo: maximum),
                .foregroundColor: UIColor(color ?? look.palette.ink)
            ]
        }
    }
}
