import SwiftUI

struct OverviewView: View {
    let selectedCoin: Coin
    let coins: [Coin]
    @ObservedObject var market: MarketDataStore
    let strategies: [StrategyFile]
    @Binding var selectedStrategyID: UUID?
    @Binding var subsection: OverviewSubsection
    let onSelectCoin: (Coin) -> Void
    let onSearch: () -> Void

    private var selectedStrategy: StrategyFile? {
        strategies.first(where: { $0.id == selectedStrategyID }) ?? strategies.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                TopHeader(
                    section: .overview,
                    trailingHint: market.statusText,
                    isLive: market.isConnected,
                    onSearch: onSearch
                )
                    .padding(.bottom, 2)

                MarketSummaryStrip(coins: coins)

                HStack(alignment: .top, spacing: 16) {
                    MarketFocusCard(coin: selectedCoin, market: market)
                        .frame(maxWidth: .infinity)

                    WatchlistCard(
                        coins: coins,
                        selectedCoinID: selectedCoin.id,
                        onSelect: onSelectCoin
                    )
                    .frame(width: 316)
                }

                StrategySimulationPanel(
                    strategy: selectedStrategy,
                    availableStrategies: strategies,
                    selectedStrategyID: $selectedStrategyID,
                    subsection: $subsection
                )
            }
            .padding(.horizontal, 28)
            .padding(.top, 40)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            if selectedStrategyID == nil {
                selectedStrategyID = strategies.first?.id
            }
            syncChartToSelectedStrategy()
        }
        .onChange(of: selectedStrategyID) { _, _ in
            syncChartToSelectedStrategy()
        }
    }

    private func syncChartToSelectedStrategy() {
        guard
            let strategy = selectedStrategy,
            let symbol = StrategyReader.analyze(strategy).symbol,
            let base = symbol.split(separator: "/").first?.lowercased(),
            let coin = coins.first(where: { $0.id == String(base) })
        else {
            return
        }
        if coin.id != selectedCoin.id {
            onSelectCoin(coin)
        }
    }
}

private struct MarketSummaryStrip: View {
    let coins: [Coin]

    private var items: [OverviewStat] {
        let volumes = coins.compactMap(\.quoteVolume)
        let totalVolume = volumes.isEmpty ? nil : volumes.reduce(0, +)
        let sorted = coins.sorted { $0.change > $1.change }
        let leader = sorted.first
        let laggard = sorted.last
        let average = coins.isEmpty ? 0 : coins.map(\.change).reduce(0, +) / Double(coins.count)

        return [
            OverviewStat(
                title: "自选 24H 成交额",
                value: totalVolume.map(lumenCompactUSD) ?? "—",
                change: "Binance Spot",
                tone: nil
            ),
            OverviewStat(
                title: "24H 领涨",
                value: leader.map { "\($0.symbol) \(String(format: "%+.2f%%", $0.change))" } ?? "—",
                change: leader.map { lumenUSD($0.price, fractionDigits: $0.price < 1 ? 4 : 2) } ?? "—",
                tone: .positive
            ),
            OverviewStat(
                title: "24H 领跌",
                value: laggard.map { "\($0.symbol) \(String(format: "%+.2f%%", $0.change))" } ?? "—",
                change: laggard.map { lumenUSD($0.price, fractionDigits: $0.price < 1 ? 4 : 2) } ?? "—",
                tone: .negative
            ),
            OverviewStat(
                title: "平均涨跌幅",
                value: String(format: "%+.2f%%", average),
                change: "\(coins.count) 个资产等权",
                tone: average >= 0 ? .positive : .negative
            )
        ]
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                    Text(item.value)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                        .monospacedDigit()
                    Text(item.change)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(changeColor(for: item.tone))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if index < items.count - 1 {
                    Rectangle()
                        .fill(KairosTheme.hairline)
                        .frame(width: 1, height: 42)
                        .padding(.horizontal, 18)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 15)
        .lumenPanel(radius: 18, raised: true)
    }

    private func changeColor(for tone: OverviewTone?) -> Color {
        switch tone {
        case .positive: KairosTheme.mint
        case .negative: KairosTheme.coral
        case nil: KairosTheme.textSecondary
        }
    }
}

private enum OverviewTone {
    case positive
    case negative
}

private struct OverviewStat {
    let title: String
    let value: String
    let change: String
    let tone: OverviewTone?
}

private struct MarketFocusCard: View {
    let coin: Coin
    @ObservedObject var market: MarketDataStore
    @State private var timeframe = "24H"

    private let timeframes = ["1H", "24H", "1W", "1M", "1Y"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                CoinGlyph(coin: coin, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 7) {
                        Text(coin.name)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(KairosTheme.textPrimary)
                        Text(coin.symbol)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(KairosTheme.textSecondary)
                    }
                    Text("\(coin.symbol) / USD")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundStyle(KairosTheme.textTertiary)
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(coin.formattedPrice)
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    TrendPill(change: coin.change, compact: true)
                }
            }

            DividerGlow()
                .padding(.vertical, 14)

            HStack {
                Text("价格走势")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(KairosTheme.textSecondary)
                Text("Binance K 线 · 可悬停查看点位")
                    .font(.system(size: 10.5, weight: .regular))
                    .foregroundStyle(KairosTheme.textTertiary)

                Spacer()

                HStack(spacing: 2) {
                    ForEach(timeframes, id: \.self) { item in
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                timeframe = item
                            }
                        } label: {
                            Text(item)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(timeframe == item ? Color.white : KairosTheme.textSecondary)
                                .padding(.horizontal, 9)
                                .frame(height: 26)
                                .background {
                                    if timeframe == item {
                                        Capsule().fill(KairosTheme.accent)
                                    }
                                }
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.12), in: Capsule())
            }
            .padding(.bottom, 10)

            Group {
                if market.chartLoading {
                    ChartStatusView(isLoading: true, message: "正在载入 \(coin.symbol) K 线…")
                } else if let error = market.chartError {
                    ChartStatusView(isLoading: false, message: error)
                } else if market.chartPrices.count > 1 {
                    MarketChartView(
                        values: market.chartPrices,
                        volumes: market.chartVolumes,
                        accent: KairosTheme.accent,
                        height: 272
                    )
                    .id("\(coin.id)-\(timeframe)-\(market.chartPrices.count)")
                } else {
                    ChartStatusView(isLoading: true, message: "等待交易所 K 线…")
                }
            }
            .frame(height: 272)
            .task(id: "\(coin.id)-\(timeframe)") {
                market.loadChart(coinID: coin.id, timeframe: timeframe)
            }

            HStack(spacing: 20) {
                InlineStat(label: "24H 高", value: lumenUSD(coin.high24h ?? coin.price))
                InlineStat(label: "24H 低", value: lumenUSD(coin.low24h ?? coin.price))
                InlineStat(label: "24H 量", value: coin.volume)
                Spacer()
                Text("Binance Spot · \(timeframe)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(KairosTheme.textTertiary)
            }
            .padding(.top, 10)
        }
        .padding(20)
        .frame(height: 444)
        .lumenPanel(radius: 20)
    }
}

private struct ChartStatusView: View {
    let isLoading: Bool
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            if isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            Color(nsColor: .quaternaryLabelColor).opacity(0.05),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }
}

private struct InlineStat: View {
    let label: String
    let value: String

    var body: some View {
        HStack(spacing: 5) {
            Text(label)
                .font(.system(size: 10.5))
                .foregroundStyle(KairosTheme.textTertiary)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
                .monospacedDigit()
        }
    }
}

private struct WatchlistCard: View {
    let coins: [Coin]
    let selectedCoinID: String
    let onSelect: (Coin) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("自选")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                Spacer()
                Button {} label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(KairosTheme.textSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("添加自选资产")
            }
            .padding(.bottom, 10)

            DividerGlow()
                .padding(.bottom, 7)

            VStack(spacing: 2) {
                ForEach(coins) { coin in
                    WatchRow(coin: coin, isSelected: coin.id == selectedCoinID) {
                        onSelect(coin)
                    }
                }
            }

            Spacer(minLength: 8)

            Text("6 个资产 · Binance Spot 公共行情")
                .font(.system(size: 10.5))
                .foregroundStyle(KairosTheme.textTertiary)
        }
        .padding(18)
        .frame(height: 444)
        .lumenPanel(radius: 20)
    }
}

private struct WatchRow: View {
    let coin: Coin
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                CoinGlyph(coin: coin, size: 30)

                VStack(alignment: .leading, spacing: 1) {
                    Text(coin.symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text(coin.name)
                        .font(.system(size: 10))
                        .foregroundStyle(KairosTheme.textTertiary)
                        .lineLimit(1)
                }
                .frame(width: 61, alignment: .leading)

                Sparkline(
                    values: coin.sparkline,
                    color: coin.change >= 0 ? KairosTheme.mint : KairosTheme.coral,
                    lineWidth: 1.4
                )
                .frame(width: 43, height: 22)

                Spacer(minLength: 2)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(coin.formattedPrice)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textPrimary)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text(coin.formattedChange)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(coin.change >= 0 ? KairosTheme.mint : KairosTheme.coral)
                        .monospacedDigit()
                }
                .frame(width: 77, alignment: .trailing)
            }
            .padding(.horizontal, 8)
            .frame(height: 46)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                        ? KairosTheme.accent.opacity(0.12)
                        : Color(nsColor: .quaternaryLabelColor).opacity(isHovering ? 0.08 : 0)
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovering = hovering
            }
        }
    }
}

private struct StrategyEntryCard: View {
    let action: () -> Void

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(KairosTheme.accent.opacity(0.14))
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(KairosTheme.accent)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text("策略工坊")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                Text("导入 .py 文件并查看只读源码预览；导入记录保存在本机，不执行策略。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(KairosTheme.textSecondary)
            }

            Spacer()

            Button(action: action) {
                HStack(spacing: 6) {
                    Text("打开策略工坊")
                        .font(.system(size: 12, weight: .medium))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(KairosTheme.textPrimary)
                .padding(.horizontal, 14)
                .frame(height: 34)
                .functionalGlass(in: Capsule(), interactive: true)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 14)
        .lumenPanel(radius: 18)
    }
}
