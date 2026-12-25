import SwiftUI

struct AmbientBackground: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                KairosTheme.canvas

                Circle()
                    .fill(Color(nsColor: .systemBlue).opacity(0.075))
                    .frame(width: proxy.size.width * 0.48)
                    .blur(radius: 150)
                    .offset(x: -proxy.size.width * 0.36, y: -proxy.size.height * 0.37)

                Circle()
                    .fill(Color(nsColor: .systemTeal).opacity(0.045))
                    .frame(width: proxy.size.width * 0.38)
                    .blur(radius: 160)
                    .offset(x: proxy.size.width * 0.27, y: proxy.size.height * 0.34)

                LinearGradient(
                    colors: [Color.white.opacity(0.018), Color.clear, Color.black.opacity(0.035)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
        .ignoresSafeArea()
    }
}

struct BrandMark: View {
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                .fill(KairosTheme.brandGradient)
                .overlay {
                    RoundedRectangle(cornerRadius: size * 0.29, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
                }
                .shadow(color: KairosTheme.accent.opacity(0.16), radius: 8, y: 3)

            RisingSparkShape()
                .stroke(
                    Color(hex: 0x071426),
                    style: StrokeStyle(lineWidth: size * 0.085, lineCap: .round, lineJoin: .round)
                )
                .frame(width: size * 0.58, height: size * 0.48)
                .offset(y: size * 0.015)

            Circle()
                .fill(Color(hex: 0xF8FFFC))
                .frame(width: size * 0.105, height: size * 0.105)
                .offset(x: size * 0.215, y: -size * 0.105)
                .shadow(color: .white.opacity(0.8), radius: 4)
        }
        .frame(width: size, height: size)
    }
}

struct RisingSparkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY * 0.73))
        path.addCurve(
            to: CGPoint(x: rect.width * 0.36, y: rect.height * 0.62),
            control1: CGPoint(x: rect.width * 0.11, y: rect.height * 0.6),
            control2: CGPoint(x: rect.width * 0.24, y: rect.height * 0.82)
        )
        path.addCurve(
            to: CGPoint(x: rect.width * 0.65, y: rect.height * 0.4),
            control1: CGPoint(x: rect.width * 0.47, y: rect.height * 0.43),
            control2: CGPoint(x: rect.width * 0.53, y: rect.height * 0.55)
        )
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.height * 0.1),
            control1: CGPoint(x: rect.width * 0.77, y: rect.height * 0.25),
            control2: CGPoint(x: rect.width * 0.88, y: rect.height * 0.1)
        )
        return path
    }
}

struct CoinGlyph: View {
    let coin: Coin
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [coin.colorA.opacity(0.28), coin.colorA.opacity(0.13)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay {
                    Circle()
                        .strokeBorder(coin.colorA.opacity(0.28), lineWidth: 1)
                }

            Text(coin.glyph)
                .font(.system(size: size * 0.48, weight: .black, design: .rounded))
                .foregroundStyle(coin.colorA)
        }
        .frame(width: size, height: size)
    }
}

struct TrendPill: View {
    let change: Double
    var compact: Bool = false

    private var color: Color {
        change >= 0 ? KairosTheme.mint : KairosTheme.coral
    }

    var body: some View {
        HStack(spacing: compact ? 3 : 5) {
            Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                .font(.system(size: compact ? 9 : 10, weight: .bold))
            Text(String(format: "%@%.2f%%", change >= 0 ? "+" : "", change))
                .font(.system(size: compact ? 11 : 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 8 : 10)
        .padding(.vertical, compact ? 4 : 6)
        .background(color.opacity(0.10), in: Capsule())
    }
}

struct Sparkline: View {
    let values: [Double]
    let color: Color
    var lineWidth: CGFloat = 1.8

    var body: some View {
        ZStack {
            SparklineArea(values: values)
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.14), color.opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            SparklinePath(values: values)
                .trim(from: 0, to: 1)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                )
        }
        .padding(.vertical, 2)
        .accessibilityHidden(true)
    }
}

private struct SparklinePath: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        guard values.count > 1, let low = values.min(), let high = values.max() else {
            return Path()
        }
        let span = max(high - low, 0.00001)
        let points = values.enumerated().map { index, value in
            CGPoint(
                x: rect.minX + CGFloat(index) / CGFloat(values.count - 1) * rect.width,
                y: rect.maxY - CGFloat((value - low) / span) * rect.height
            )
        }
        var path = Path()
        path.move(to: points[0])
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        return path
    }
}

private struct SparklineArea: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        guard values.count > 1, let low = values.min(), let high = values.max() else {
            return Path()
        }
        let span = max(high - low, 0.00001)
        var path = Path()
        for (index, value) in values.enumerated() {
            let point = CGPoint(
                x: rect.minX + CGFloat(index) / CGFloat(values.count - 1) * rect.width,
                y: rect.maxY - CGFloat((value - low) / span) * rect.height
            )
            index == 0 ? path.move(to: point) : path.addLine(to: point)
        }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct PaneTitle: View {
    let eyebrow: String?
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?

    init(_ title: LocalizedStringKey, eyebrow: String? = nil, subtitle: LocalizedStringKey? = nil) {
        self.title = title
        self.eyebrow = eyebrow
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(KairosTheme.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(KairosTheme.textSecondary)
            }
        }
    }
}

struct IconButton: View {
    let icon: String
    var badge: Bool = false
    var action: () -> Void = {}

    var body: some View {
        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .frame(width: 36, height: 36)
                    .functionalGlass(in: Circle(), interactive: true)

                if badge {
                    Circle()
                        .fill(KairosTheme.accent)
                        .frame(width: 6, height: 6)
                        .overlay(Circle().stroke(KairosTheme.canvas, lineWidth: 2))
                        .offset(x: 1, y: -1)
                }
            }
        }
        .buttonStyle(PressLiftButtonStyle(hoverScale: 1.06))
    }
}

struct GlassTag: View {
    let text: String
    var icon: String?
    var color: Color = KairosTheme.textSecondary

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundStyle(color.opacity(0.94))
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.18), in: Capsule())
    }
}

struct LiveDot: View {
    var color: Color = KairosTheme.mint

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.16))
                .frame(width: 10, height: 10)
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
        }
    }
}

struct DividerGlow: View {
    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [Color.clear, KairosTheme.hairline, Color.clear],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: 1)
    }
}
