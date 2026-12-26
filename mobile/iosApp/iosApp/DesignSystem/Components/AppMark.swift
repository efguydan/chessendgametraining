import SwiftUI

/// The app's icon, as a picture inside the app. It is the same in every theme.
///
/// A new icon means replacing two assets: `AppIcon` for the home screen, and `AppMark`, its default drawing.
struct AppMark: View {
    let size: CGFloat

    var body: some View {
        Image("AppMark")
            .resizable()
            .frame(width: size, height: size)
            // The home screen's proportions.
            .clipShape(.rect(cornerRadius: size * 0.225))
            .accessibilityHidden(true)
    }
}
