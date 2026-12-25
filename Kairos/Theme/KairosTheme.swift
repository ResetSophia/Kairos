import SwiftUI

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

enum KairosTheme {
    // Semantic system colors keep the interface at home in both appearances.
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let canvasDeep = Color(nsColor: .underPageBackgroundColor)
    static let surface = Color(nsColor: .controlBackgroundColor)
    static let surfaceRaised = Color(nsColor: .controlBackgroundColor)
    static let hairline = Color(nsColor: .separatorColor).opacity(0.55)
    static let textPrimary = Color(nsColor: .labelColor)
    static let textSecondary = Color(nsColor: .secondaryLabelColor)
    static let textTertiary = Color(nsColor: .tertiaryLabelColor)

    static let accent = Color(nsColor: .systemBlue)
    static let mint = Color(nsColor: .systemGreen)
    static let cyan = Color(nsColor: .systemBlue)
    static let blue = Color(nsColor: .systemBlue)
    static let coral = Color(nsColor: .systemRed)
    static let amber = Color(nsColor: .systemOrange)
    static let violet = Color(nsColor: .systemPurple)

    static let brandGradient = LinearGradient(
        colors: [Color(hex: 0x1677FF), Color(hex: 0x58B8FF)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// Content surfaces stay opaque. Liquid Glass is reserved for navigation and
/// functional controls that float above this layer.
struct PanelModifier: ViewModifier {
    var radius: CGFloat = 18
    var raised: Bool = false

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(KairosTheme.surface)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(Color.white.opacity(raised ? 0.018 : 0))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .strokeBorder(KairosTheme.hairline, lineWidth: 0.75)
                    }
                    .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 4)
            }
    }
}

extension View {
    func lumenPanel(radius: CGFloat = 18, raised: Bool = false) -> some View {
        modifier(PanelModifier(radius: min(radius, 20), raised: raised))
    }
}

/// Native Liquid Glass on macOS 26 and later. Earlier systems receive a
/// system material fallback instead of a hand-drawn imitation.
private struct FunctionalGlassModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let shape: S
    let interactive: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Color(nsColor: .controlBackgroundColor), in: shape)
                .overlay { shape.strokeBorder(KairosTheme.hairline, lineWidth: 1) }
        } else if #available(macOS 26.0, *) {
            content.glassEffect(
                interactive ? Glass.regular.interactive() : Glass.regular,
                in: shape
            )
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay { shape.strokeBorder(Color.white.opacity(0.10), lineWidth: 1) }
        }
    }
}

extension View {
    func functionalGlass<S: InsettableShape>(
        in shape: S,
        interactive: Bool = false
    ) -> some View {
        modifier(FunctionalGlassModifier(shape: shape, interactive: interactive))
    }
}

struct PressLiftButtonStyle: ButtonStyle {
    var hoverScale: CGFloat = 1.0
    @State private var isHovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .brightness(isHovering ? 0.012 : 0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.12), value: isHovering)
            .onHover { hovering in
                isHovering = hovering
            }
    }
}
