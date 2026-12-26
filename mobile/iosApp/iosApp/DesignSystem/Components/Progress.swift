import SwiftUI

/// How much of something is done, as a thin bar.
struct ProgressBar: View {
    /// Between 0 and 1.
    let fraction: Double
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(palette.solved)
                // The first step already shows.
                .frame(width: fraction > 0 ? max(proxy.size.height, proxy.size.width * fraction) : 0)
        }
        .frame(height: 5)
        .background(palette.inset, in: .capsule)
        .animation(Motion.progress, value: fraction)
        .accessibilityHidden(true)
    }
}

/// How much of something is done, as a ring.
struct ProgressRing: View {
    /// Between 0 and 1.
    let fraction: Double
    var size: CGFloat = 30
    @Environment(\.palette) private var palette

    var body: some View {
        let lineWidth = size / 6
        ZStack {
            Circle().stroke(palette.inset, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(palette.solved, lineWidth: lineWidth)
                .rotationEffect(.degrees(-90))
        }
        .padding(size * 0.1)
        .frame(width: size, height: size)
        .animation(Motion.progress, value: fraction)
        .accessibilityHidden(true)
    }
}
