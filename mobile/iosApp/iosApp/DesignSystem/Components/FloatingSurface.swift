import SwiftUI

/// What a surface that floats above the content is for.
enum FloatingRole {
    case control
    /// The main action. Solid everywhere, because glass would mix the accent with what is behind and dull it.
    case mainAction
    case sheet
}

extension View {
    /// Puts Liquid Glass behind a control, or a solid surface where there is none or the player prefers one.
    func floatingSurface(_ role: FloatingRole, in shape: some InsettableShape) -> some View {
        modifier(FloatingSurface(role: role, shape: shape))
    }

    /// Makes a floating control come and go in its own place. In a `FloatingGroup`, glass would otherwise grow out of
    /// the control beside it. Does nothing before iOS 26.
    @ViewBuilder func appearsInPlace() -> some View {
        if #available(iOS 26, *) {
            glassEffectTransition(.materialize)
        } else {
            self
        }
    }

    /// Lets content fade out under the navigation bar while it scrolls, on every screen inside. iOS 26 does that by
    /// itself, and iOS 27 ends the content with a hard line.
    @ViewBuilder func softScrollEdges() -> some View {
        // In an app built with Xcode 26, a soft edge leaves the bar on iOS 27.0 without any background.
        #if compiler(>=6.4)
        if #available(iOS 27, *) { scrollEdgeEffectStyle(.soft, for: .all) } else { self }
        #else
        if #available(iOS 27.2, *) { scrollEdgeEffectStyle(.soft, for: .all) } else { self }
        #endif
    }
}

/// Lets floating controls that are close together render, and blend, as one piece of glass.
struct FloatingGroup<Content: View>: View {
    var spacing: CGFloat = Spacing.small
    @ViewBuilder let content: Content

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: spacing) { content }
        } else {
            content
        }
    }
}

private struct FloatingSurface<S: InsettableShape>: ViewModifier {
    let role: FloatingRole
    let shape: S
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26, *), role != .mainAction, !reduceTransparency {
            content.glassEffect(glass, in: shape)
        } else {
            content.background { solidSurface }
        }
    }

    @available(iOS 26, *)
    private var glass: Glass {
        role == .sheet
            ? .regular.tint(palette.sheetGlass)
            : .regular.tint(controlTint).interactive()
    }

    private var controlTint: Color {
        if #available(iOS 27, *) { palette.controlGlassSinceIOS27 } else { palette.controlGlass }
    }

    @ViewBuilder private var solidSurface: some View {
        shape
            .fill(solidColor)
            .shadow(color: palette.shadow, radius: 9, y: 6)
        if role != .mainAction {
            shape.strokeBorder(palette.controlEdge)
            shape.strokeBorder(
                LinearGradient(
                    colors: [palette.controlHighlight, palette.controlHighlight.opacity(0)],
                    startPoint: .top, endPoint: .center
                ),
                lineWidth: 0.5
            )
        }
    }

    private var solidColor: Color {
        switch role {
        case .control: palette.control
        case .mainAction: palette.accent
        case .sheet: palette.sheet
        }
    }
}
