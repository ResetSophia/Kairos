import SwiftUI

struct MarketChartView: View {
    @EnvironmentObject private var preferences: AppPreferences
    let values: [Double]
    let volumes: [Double]
    var accent: Color = KairosTheme.mint
    var height: CGFloat = 235

    @State private var revealed = false
    @State private var hoverLocation: CGPoint?

    private var range: (low: Double, high: Double) {
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        let padding = max((high - low) * 0.14, 0.001)
        return (low - padding, high + padding)
    }

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            let insetRect = CGRect(
                x: rect.minX + 4,
                y: rect.minY + 8,
                width: max(rect.width - 62, 1),
                height: max(rect.height - 32, 1)
            )

            ZStack(alignment: .topLeading) {
                gridLines(in: insetRect)

                VolumeBarsShape(values: volumes)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.12), accent.opacity(0.025)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: insetRect.width, height: insetRect.height * 0.19)
                    .offset(x: insetRect.minX, y: insetRect.maxY - insetRect.height * 0.19)

                SmoothChartArea(values: values, low: range.low, high: range.high)
                    .fill(
                        LinearGradient(
                            colors: [accent.opacity(0.20), accent.opacity(0.065), accent.opacity(0)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: insetRect.width, height: insetRect.height)
                    .offset(x: insetRect.minX, y: insetRect.minY)

                SmoothChartLine(values: values, low: range.low, high: range.high)
                    .trim(from: 0, to: revealed ? 1 : 0)
                    .stroke(
                        LinearGradient(
                            colors: [accent.opacity(0.75), accent],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)
                    )
                    .shadow(color: accent.opacity(0.16), radius: 2)
                    .frame(width: insetRect.width, height: insetRect.height)
                    .offset(x: insetRect.minX, y: insetRect.minY)

                priceAxis(in: rect, plot: insetRect)

                if let point = pointForLast(in: insetRect) {
                    endMarker(at: point, color: accent)
                }

                if let hover = hoveredPoint(in: insetRect) {
                    crosshair(hover, plot: insetRect, width: proxy.size.width)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover(coordinateSpace: .local) { phase in
                switch phase {
                case .active(let location):
                    withAnimation(.easeOut(duration: 0.12)) {
                        hoverLocation = location
                    }
                case .ended:
                    withAnimation(.easeOut(duration: 0.16)) {
                        hoverLocation = nil
                    }
                }
            }
        }
        .frame(height: height)
        .onAppear {
            revealed = false
            if preferences.reduceMotion {
                revealed = true
            } else {
                withAnimation(.easeInOut(duration: 1.05).delay(0.08)) {
                    revealed = true
                }
            }
        }
    }

    @ViewBuilder
    private func gridLines(in plot: CGRect) -> some View {
        ForEach(0..<5, id: \.self) { index in
            let y = plot.minY + plot.height * CGFloat(index) / 4
            Path { path in
                path.move(to: CGPoint(x: plot.minX, y: y))
                path.addLine(to: CGPoint(x: plot.maxX, y: y))
            }
            .stroke(
                Color(nsColor: .separatorColor).opacity(index == 4 ? 0.50 : 0.32),
                style: StrokeStyle(lineWidth: 1, dash: index == 4 ? [] : [3, 5])
            )
        }
    }

    @ViewBuilder
    private func priceAxis(in rect: CGRect, plot: CGRect) -> some View {
        ForEach(0..<5, id: \.self) { index in
            let fraction = Double(index) / 4
            let price = range.high - (range.high - range.low) * fraction
            Text(axisLabel(price))
                .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                .foregroundStyle(KairosTheme.textTertiary)
                .monospacedDigit()
                .frame(width: 52, alignment: .trailing)
                .position(x: plot.maxX + 34, y: plot.minY + plot.height * CGFloat(fraction))
        }
    }

    private func axisLabel(_ price: Double) -> String {
        if price >= 1_000 {
            return String(format: "$%.1fk", price / 1_000)
        }
        return String(format: "$%.2f", price)
    }

    private func pointForLast(in plot: CGRect) -> CGPoint? {
        guard let last = values.last, values.count > 1 else { return nil }
        let y = plot.maxY - CGFloat((last - range.low) / (range.high - range.low)) * plot.height
        return CGPoint(x: plot.maxX, y: y)
    }

    @ViewBuilder
    private func endMarker(at point: CGPoint, color: Color) -> some View {
        Circle()
            .fill(color.opacity(0.14))
            .frame(width: 18, height: 18)
            .position(point)
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
            .overlay(Circle().stroke(KairosTheme.surface, lineWidth: 2))
            .shadow(color: color.opacity(0.28), radius: 3)
            .position(point)
    }

    private func hoveredPoint(in plot: CGRect) -> (index: Int, point: CGPoint)? {
        guard let hoverLocation, values.count > 1, plot.insetBy(dx: -12, dy: -12).contains(hoverLocation) else {
            return nil
        }
        let fraction = min(max((hoverLocation.x - plot.minX) / plot.width, 0), 1)
        let index = Int((fraction * CGFloat(values.count - 1)).rounded())
        let value = values[index]
        let y = plot.maxY - CGFloat((value - range.low) / (range.high - range.low)) * plot.height
        let x = plot.minX + CGFloat(index) / CGFloat(values.count - 1) * plot.width
        return (index, CGPoint(x: x, y: y))
    }

    @ViewBuilder
    private func crosshair(_ hover: (index: Int, point: CGPoint), plot: CGRect, width: CGFloat) -> some View {
        Path { path in
            path.move(to: CGPoint(x: hover.point.x, y: plot.minY))
            path.addLine(to: CGPoint(x: hover.point.x, y: plot.maxY))
        }
        .stroke(
            Color(nsColor: .secondaryLabelColor).opacity(0.42),
            style: StrokeStyle(lineWidth: 1, dash: [3, 4])
        )

        Circle()
            .fill(accent)
            .frame(width: 9, height: 9)
            .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.5))
            .shadow(color: accent.opacity(0.75), radius: 7)
            .position(hover.point)

        let tooltipX = min(max(hover.point.x, 72), width - 74)
        let tooltipY = max(hover.point.y - 42, 18)
        VStack(spacing: 2) {
            Text(formatHoverPrice(values[hover.index]))
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(KairosTheme.textPrimary)
                .monospacedDigit()
            Text("演示点位 \(hover.index + 1)")
                .font(.system(size: 8.5, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(KairosTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(KairosTheme.hairline, lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.18), radius: 8, y: 3)
        .position(x: tooltipX, y: tooltipY)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private func formatHoverPrice(_ value: Double) -> String {
        if value >= 1_000 {
            return lumenUSD(value, fractionDigits: 0)
        }
        return lumenUSD(value)
    }
}

private struct SmoothChartLine: Shape {
    let values: [Double]
    let low: Double
    let high: Double

    func path(in rect: CGRect) -> Path {
        let points = mappedPoints(in: rect)
        guard points.count > 1 else { return Path() }

        var path = Path()
        path.move(to: points[0])
        for index in 0..<(points.count - 1) {
            let p0 = points[max(index - 1, 0)]
            let p1 = points[index]
            let p2 = points[index + 1]
            let p3 = points[min(index + 2, points.count - 1)]
            let control1 = CGPoint(
                x: p1.x + (p2.x - p0.x) / 6,
                y: p1.y + (p2.y - p0.y) / 6
            )
            let control2 = CGPoint(
                x: p2.x - (p3.x - p1.x) / 6,
                y: p2.y - (p3.y - p1.y) / 6
            )
            path.addCurve(to: p2, control1: control1, control2: control2)
        }
        return path
    }

    private func mappedPoints(in rect: CGRect) -> [CGPoint] {
        let span = max(high - low, 0.00001)
        return values.enumerated().map { index, value in
            CGPoint(
                x: rect.minX + CGFloat(index) / CGFloat(max(values.count - 1, 1)) * rect.width,
                y: rect.maxY - CGFloat((value - low) / span) * rect.height
            )
        }
    }
}

private struct SmoothChartArea: Shape {
    let values: [Double]
    let low: Double
    let high: Double

    func path(in rect: CGRect) -> Path {
        var path = SmoothChartLine(values: values, low: low, high: high).path(in: rect)
        guard !path.isEmpty else { return path }
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct VolumeBarsShape: Shape {
    let values: [Double]

    func path(in rect: CGRect) -> Path {
        guard !values.isEmpty, let maxValue = values.max(), maxValue > 0 else { return Path() }
        let gap = max(rect.width / CGFloat(values.count) * 0.34, 1)
        let barWidth = max((rect.width - gap * CGFloat(values.count - 1)) / CGFloat(values.count), 1)
        var path = Path()
        for (index, value) in values.enumerated() {
            let height = max(CGFloat(value / maxValue) * rect.height, 2)
            let x = rect.minX + CGFloat(index) * (barWidth + gap)
            let barRect = CGRect(x: x, y: rect.maxY - height, width: barWidth, height: height)
            path.addRoundedRect(in: barRect, cornerSize: CGSize(width: barWidth / 2, height: barWidth / 2))
        }
        return path
    }
}
