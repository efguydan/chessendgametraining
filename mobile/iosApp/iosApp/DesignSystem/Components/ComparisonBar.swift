import SwiftUI

/// A bar whose length shows a value against the largest one beside it.
struct ComparisonBar: View {
    /// Between 0 and 1.
    let fraction: Double
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(color)
                .frame(width: max(proxy.size.height, proxy.size.width * fraction))
        }
        .frame(height: 14)
        .accessibilityHidden(true)
    }
}
