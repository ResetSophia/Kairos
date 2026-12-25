import SwiftUI

struct MarketsView: View {
    @Binding var selectedCoinID: String
    @ObservedObject var market: MarketDataStore
    let onOpenStrategies: () -> Void
    let onSearch: () -> Void
    @State private var filter = "全部"

    private var selectedCoin: Coin {
        market.coins.first(where: { $0.id == selectedCoinID }) ?? market.coins[0]
    }

    private var displayedCoins: [Coin] {
        switch filter {
        case "涨幅":
            market.coins.sorted { $0.change > $1.change }
        case "成交额":
            market.coins.sorted { ($0.quoteVolume ?? 0) > ($1.quoteVolume ?? 0) }
        default:
            market.coins
        }
    }

    private var totalVolume: Double {
        market.coins.compactMap(\.quoteVolume).reduce(0, +)
    }

    private var averageChange: Double {
        guard !market.coins.isEmpty else { return 0 }
        return market.coins.map(\.change).reduce(0, +) / Double(market.coins.count)
    }

    private var advancingCount: Int {
        market.coins.filter { $0.change >= 0 }.count

    }

    private var decliningCount: Int {
        market.coins.filter { $0.change < 0 }.count
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TopHeader(
                    section: .markets,
                    trailingHint: market.statusText,
                    isLive: market.isConnected,
                    onSearch: onSearch
                )
                    .padding(.bottom, 3)

                HStack(spacing: 14) {
                    MarketStatCard(
                        title: "自选 24H 成交额",
                        value: lumenCompactUSD(totalVolume),
                        change: "\(market.coins.count) 个 Binance 交易对",
                        icon: "chart.bar.fill",
                        color: KairosTheme.accent
                    )
                    MarketStatCard(
                        title: "平均涨跌幅",
                        value: String(format: "%+.2f%%", averageChange),
                        change: "自选等权平均",
                        icon: "arrow.up.arrow.down",
                        color: KairosTheme.mint,
                        rising: averageChange >= 0
                    )
                    MarketStatCard(
                        title: "上涨 / 下跌",
                        value: "\(advancingCount) / \(decliningCount)",
                        change: "24H 涨跌家数",
                        icon: "chart.pie.fill",
                        color: KairosTheme.amber,
                        rising: false
                    )
                    MarketStatCard(
                        title: "数据源",
                        value: "Binance Spot",
                        change: "\(market.statusText) · \(market.transportDetail)",
                        icon: "dot.radiowaves.left.and.right",
                        color: KairosTheme.accent,
                        rising: market.isConnected
                    )
                }

                HStack(alignment: .top, spacing: 18) {
                    marketTable
                        .frame(maxWidth: .infinity)

                    AssetSnapshotCard(coin: selectedCoin)
                        .frame(width: 314)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
    }

    private var marketTable: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack {
                PaneTitle("市场行情", eyebrow: "LIVE MARKET", subtitle: "点击任意资产，切换右侧速览。")
                Spacer()
                HStack(spacing: 5) {
                    ForEach(["全部", "涨幅", "成交额"], id: \.self) { item in
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                filter = item
                            }
                        } label: {
                            Text(item)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(filter == item ? KairosTheme.textPrimary : KairosTheme.textSecondary)
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(
                                    filter == item
                                    ? Color(nsColor: .quaternaryLabelColor).opacity(0.16)
                                    : Color.clear,
                                    in: Capsule()
                                )
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.07), in: Capsule())
            }

            DividerGlow()

            HStack(spacing: 0) {
                Text("资产")
                    .frame(width: 174, alignment: .leading)
                Text("最新价")
                    .frame(width: 100, alignment: .trailing)
                Text("24H")
                    .frame(width: 90, alignment: .trailing)
                Text("24H 最高")
                    .frame(width: 102, alignment: .trailing)
                Text("24H 成交额")
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text("走势")
                    .frame(width: 72, alignment: .trailing)
            }
            .font(.system(size: 9.5, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(KairosTheme.textTertiary)
            .padding(.horizontal, 12)

            VStack(spacing: 5) {
                ForEach(displayedCoins) { coin in
                    MarketTableRow(
                        coin: coin,
                        isSelected: coin.id == selectedCoinID
                    ) {
                        withAnimation(.easeInOut(duration: 0.24)) {
                            selectedCoinID = coin.id
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lumenPanel(radius: 20)
    }
}

private struct MarketStatCard: View {
    let title: String
    let value: String
    let change: String
    let icon: String
    let color: Color
    var rising: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .frame(width: 28, height: 28)
                    .background(
                        Color(nsColor: .quaternaryLabelColor).opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
            }

            Text(value)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(KairosTheme.textPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            HStack(spacing: 5) {
                Image(systemName: rising ? "arrow.up.right" : "sparkles")
                    .font(.system(size: 8.5, weight: .bold))
                Text(change)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
            }
            .foregroundStyle(rising ? KairosTheme.mint : KairosTheme.textSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lumenPanel(radius: 20, raised: true)
    }
}

private struct MarketTableRow: View {
    let coin: Coin
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                HStack(spacing: 10) {
                    CoinGlyph(coin: coin, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(coin.symbol)
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .foregroundStyle(KairosTheme.textPrimary)
                        Text(coin.name)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(KairosTheme.textTertiary)
                    }
                }
                .frame(width: 174, alignment: .leading)

                Text(coin.formattedPrice)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(KairosTheme.textPrimary)
                    .monospacedDigit()
                    .frame(width: 100, alignment: .trailing)

                Text(coin.formattedChange)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(coin.change >= 0 ? KairosTheme.mint : KairosTheme.coral)
                    .monospacedDigit()
                    .frame(width: 90, alignment: .trailing)

                Text(lumenUSD(coin.high24h ?? coin.price))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .monospacedDigit()
                    .frame(width: 102, alignment: .trailing)

                Text(coin.volume)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .monospacedDigit()
                    .frame(maxWidth: .infinity, alignment: .trailing)

                Sparkline(
                    values: coin.sparkline,
                    color: coin.change >= 0 ? KairosTheme.mint : KairosTheme.coral,
                    lineWidth: 1.6
                )
                .frame(width: 58, height: 27)
                .frame(width: 72, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .frame(height: 55)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        isSelected
                        ? KairosTheme.accent.opacity(0.11)
                        : Color(nsColor: .quaternaryLabelColor).opacity(isHovering ? 0.08 : 0)
                    )
                    .overlay {
                        if isSelected {
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(KairosTheme.accent.opacity(0.16), lineWidth: 1)
                        }
                    }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovering = hovering
            }
        }
    }
}

private struct AssetSnapshotCard: View {
    let coin: Coin

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                PaneTitle("资产速览", eyebrow: "SNAPSHOT")
                Spacer()
                Button {} label: {
                    Image(systemName: "star.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(KairosTheme.amber)
                        .frame(width: 30, height: 30)
                        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.10), in: Circle())
                }
                .buttonStyle(PressLiftButtonStyle(hoverScale: 1.06))
            }

            HStack(spacing: 13) {
                CoinGlyph(coin: coin, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(coin.name)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text("\(coin.symbol) · 24H 成交额 \(coin.volume)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(coin.formattedPrice)
                    .font(.system(size: 29, weight: .bold, design: .rounded))
                    .foregroundStyle(KairosTheme.textPrimary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                TrendPill(change: coin.change)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(nsColor: .quaternaryLabelColor).opacity(0.10),
                                Color(nsColor: .quaternaryLabelColor).opacity(0.04)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )

                Sparkline(
                    values: coin.sparkline,
                    color: coin.change >= 0 ? KairosTheme.mint : KairosTheme.coral,
                    lineWidth: 2.1
                )
                .padding(.horizontal, 11)
                .padding(.vertical, 15)
            }
            .frame(height: 84)
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(KairosTheme.hairline, lineWidth: 1)
            }

            DividerGlow()

            VStack(spacing: 13) {
                SnapshotRow(label: "24H 最高", value: lumenUSD(coin.high24h ?? coin.price), accent: false)
                SnapshotRow(label: "24H 最低", value: lumenUSD(coin.low24h ?? coin.price), accent: false)
                SnapshotRow(label: "24H 成交额", value: coin.volume, accent: false)
                SnapshotRow(
                    label: "24H 涨跌额",
                    value: lumenUSD(
                        coin.price * coin.change / 100,
                        fractionDigits: coin.price < 1 ? 4 : 2
                    ),
                    accent: coin.change >= 0
                )
            }

            HStack(spacing: 7) {
                Image(systemName: "info.circle")
                    .font(.system(size: 10, weight: .semibold))
                Text("行情来自 Binance Spot 公共接口")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(KairosTheme.textTertiary)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lumenPanel(radius: 20, raised: true)
    }

}

private struct SnapshotRow: View {
    let label: String
    let value: String
    let accent: Bool

    var body: some View {
        HStack {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
            Spacer()
            Text(value)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(accent ? KairosTheme.mint : KairosTheme.textPrimary)
                .monospacedDigit()
        }
    }
}
