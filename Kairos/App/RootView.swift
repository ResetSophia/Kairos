import SwiftUI

struct RootView: View {
    @StateObject private var market = MarketDataStore()
    @EnvironmentObject private var preferences: AppPreferences
    @State private var section: AppSection = .overview
    @State private var overviewSubsection: OverviewSubsection = .comparison
    @State private var selectedCoinID = "btc"
    @State private var selectedStrategyID: UUID?
    @State private var strategies: [StrategyFile] = StrategyStorage.loadImported() + SampleData.initialStrategies
    @State private var importPulse = false
    @State private var showSearch = false
    @State private var sidebarCollapsed = UserDefaults.standard.bool(forKey: "ui.sidebarCollapsed")

    private var sidebarAnimation: Animation? {
        preferences.reduceMotion
        ? nil
        : .spring(response: 0.48, dampingFraction: 0.80, blendDuration: 0.14)
    }

    private var selectedCoin: Coin {
        market.coins.first(where: { $0.id == selectedCoinID }) ?? market.coins[0]
    }

    var body: some View {
        ZStack(alignment: .leading) {
            AmbientBackground()

            Group {
                switch section {
                case .overview:
                    OverviewView(
                        selectedCoin: selectedCoin,
                        coins: market.coins,
                        market: market,
                        strategies: strategies,
                        selectedStrategyID: $selectedStrategyID,
                        subsection: $overviewSubsection,
                        onSelectCoin: { coin in
                            withAnimation(.easeInOut(duration: 0.18)) {
                                selectedCoinID = coin.id
                            }
                        },
                        onSearch: { showSearch = true }
                    )

                case .markets:
                    MarketsView(
                        selectedCoinID: $selectedCoinID,
                        market: market,
                        onOpenStrategies: {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                section = .strategies
                            }
                        },
                        onSearch: { showSearch = true }
                    )

                case .strategies:
                    StrategiesView(
                        strategies: $strategies,
                        selectedStrategyID: $selectedStrategyID,
                        importPulse: $importPulse,
                        feedStatus: market.statusText,
                        isLive: market.isConnected,
                        onSearch: { showSearch = true }
                    )
                }
            }
            .id(section)
            .transition(.opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.leading, sidebarCollapsed ? 74 : 234)
            .clipped()
            .animation(sidebarAnimation, value: sidebarCollapsed)

            SidebarView(
                selection: $section,
                overviewSubsection: $overviewSubsection,
                isCollapsed: $sidebarCollapsed,
                strategyCount: strategies.count,
                feedStatus: market.statusText,
                transportDetail: market.transportDetail,
                isLive: market.isConnected,
                onToggle: toggleSidebar
            )
            .frame(width: sidebarCollapsed ? 64 : 224)
            .padding(.leading, 10)
            .padding(.top, 44)
            .padding(.bottom, 10)
            .animation(sidebarAnimation, value: sidebarCollapsed)

            if showSearch {
                SearchPalette(
                    coins: market.coins,
                    strategies: strategies,
                    onSelectCoin: { coin in
                        selectedCoinID = coin.id
                        section = .overview
                        showSearch = false
                    },
                    onSelectStrategy: { strategy in
                        selectedStrategyID = strategy.id
                        section = .overview
                        showSearch = false
                    },
                    onDismiss: { showSearch = false }
                )
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .background(KairosTheme.canvas)
        .background {
            Button("") { showSearch = true }
                .keyboardShortcut("k", modifiers: .command)
                .buttonStyle(.plain)
                .frame(width: 1, height: 1)
                .opacity(0.001)
                .accessibilityHidden(true)
        }
        .ignoresSafeArea(.container, edges: .top)
        .task {
            market.start()
        }
        .onChange(of: strategies) { _, updated in
            StrategyStorage.save(updated)
        }
        .onChange(of: sidebarCollapsed) { _, collapsed in
            UserDefaults.standard.set(collapsed, forKey: "ui.sidebarCollapsed")
        }
        .transaction { transaction in
            if preferences.reduceMotion {
                transaction.disablesAnimations = true
            }
        }
    }

    private func toggleSidebar() {
        if preferences.reduceMotion {
            sidebarCollapsed.toggle()
        } else {
            withAnimation(.spring(response: 0.48, dampingFraction: 0.80, blendDuration: 0.14)) {
                sidebarCollapsed.toggle()
            }
        }
    }
}

struct TopHeader: View {
    @Environment(\.locale) private var locale
    let section: AppSection
    var trailingHint: String = "Binance 实时"
    var isLive: Bool = true
    var onSearch: () -> Void = {}

    private var dateLabel: String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = locale.identifier.hasPrefix("zh") ? "M月d日 EEEE" : "MMM d · EEEE"
        return formatter.string(from: Date())
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 7) {
                    Text(dateLabel)
                    Text("·")
                    HStack(spacing: 5) {
                        LiveDot(color: isLive ? KairosTheme.mint : KairosTheme.amber)
                        Text(trailingHint)
                            .foregroundStyle(KairosTheme.textSecondary)
                    }
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(KairosTheme.textTertiary)

                Text(section.title)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(KairosTheme.textPrimary)
            }

            Spacer(minLength: 20)

            if #available(macOS 26.0, *) {
                GlassEffectContainer(spacing: 8) {
                    headerControls
                }
            } else {
                headerControls
            }
        }
    }

    private var headerControls: some View {
        HStack(spacing: 8) {
            Button(action: onSearch) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(KairosTheme.textSecondary)
                    Text("搜索资产或策略")
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(KairosTheme.textTertiary)
                    Spacer(minLength: 14)
                    Text("⌘ K")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(KairosTheme.textTertiary)
                }
                .padding(.horizontal, 13)
                .frame(width: 224, height: 36)
                .functionalGlass(in: Capsule(), interactive: true)
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("搜索资产或策略")

            AccountHoverButton()
        }
    }
}

private struct SearchPalette: View {
    let coins: [Coin]
    let strategies: [StrategyFile]
    let onSelectCoin: (Coin) -> Void
    let onSelectStrategy: (StrategyFile) -> Void
    let onDismiss: () -> Void

    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var normalizedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var matchedCoins: [Coin] {
        guard !normalizedQuery.isEmpty else { return [] }
        return coins.filter { coin in
            let aliases = coinAliases[coin.id] ?? []
            return [coin.symbol, coin.name, coin.id].contains(where: {
                $0.lowercased().contains(normalizedQuery)
            }) || aliases.contains(where: { $0.contains(normalizedQuery) })
        }
    }

    private var matchedStrategies: [StrategyFile] {
        guard !normalizedQuery.isEmpty else { return [] }
        return strategies.filter {
            $0.name.lowercased().contains(normalizedQuery)
                || $0.filename.lowercased().contains(normalizedQuery)
        }
    }

    private let coinAliases: [String: [String]] = [
        "btc": ["比特币", "比特"],
        "eth": ["以太坊", "以太"],
        "sol": ["索拉纳"],
        "link": ["链环"],
        "avax": ["雪崩"],
        "doge": ["狗狗币", "狗币"]
    ]

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.20)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture(perform: onDismiss)

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(KairosTheme.textSecondary)

                    TextField("搜索资产、策略或文件名", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 15))
                        .focused($searchFocused)
                        .onSubmit(activateFirstResult)

                    if !query.isEmpty {
                        Button {
                            query = ""
                            searchFocused = true
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(KairosTheme.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("清除搜索")
                    }

                    Text("esc")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(KairosTheme.textTertiary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                }
                .padding(.horizontal, 18)
                .frame(height: 54)

                Divider()
                    .overlay(KairosTheme.hairline)

                if query.isEmpty {
                    searchHint
                } else if matchedCoins.isEmpty && matchedStrategies.isEmpty {
                    emptyResults
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 4) {
                            if !matchedCoins.isEmpty {
                                resultSectionTitle("资产", count: matchedCoins.count)
                                ForEach(matchedCoins) { coin in
                                    CoinSearchRow(coin: coin) {
                                        onSelectCoin(coin)
                                    }
                                }
                            }

                            if !matchedStrategies.isEmpty {
                                resultSectionTitle("策略", count: matchedStrategies.count)
                                    .padding(.top, matchedCoins.isEmpty ? 0 : 8)
                                ForEach(matchedStrategies) { strategy in
                                    StrategySearchRow(strategy: strategy) {
                                        onSelectStrategy(strategy)
                                    }
                                }
                            }
                        }
                        .padding(8)
                    }
                    .frame(maxHeight: 330)
                }

                Divider()
                    .overlay(KairosTheme.hairline)

                HStack {
                    Text("输入代码、名称或中文别名")
                    Spacer()
                    Text("回车打开首个结果")
                }
                .font(.system(size: 10.5))
                .foregroundStyle(KairosTheme.textTertiary)
                .padding(.horizontal, 18)
                .frame(height: 34)
            }
            .frame(width: 560)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(KairosTheme.hairline, lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.28), radius: 28, y: 14)
            .padding(.top, 118)
            .onExitCommand(perform: onDismiss)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                searchFocused = true
            }
        }
    }

    private var searchHint: some View {
        VStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(KairosTheme.textTertiary)
            Text("搜索资产或已导入策略")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
            Text("例如 BTC、比特币、ETH、mean_reversion.py")
                .font(.system(size: 11))
                .foregroundStyle(KairosTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 180)
    }

    private var emptyResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(KairosTheme.textTertiary)
            Text("没有找到“\(query)”")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
            Text("试试交易代码、中文别名或 .py 文件名")
                .font(.system(size: 11))
                .foregroundStyle(KairosTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 160)
    }

    private func resultSectionTitle(_ title: String, count: Int) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("\(count)")
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(KairosTheme.textSecondary)
        .padding(.horizontal, 10)
        .padding(.top, 6)
        .padding(.bottom, 2)
    }

    private func activateFirstResult() {
        if let coin = matchedCoins.first {
            onSelectCoin(coin)
        } else if let strategy = matchedStrategies.first {
            onSelectStrategy(strategy)
        }
    }
}

private struct CoinSearchRow: View {
    let coin: Coin
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                CoinGlyph(coin: coin, size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(coin.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text(coin.symbol)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 1) {
                    Text(coin.formattedPrice)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textPrimary)
                        .monospacedDigit()
                    Text(coin.formattedChange)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(coin.change >= 0 ? KairosTheme.mint : KairosTheme.coral)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 48)
            .background(
                Color(nsColor: .quaternaryLabelColor).opacity(hovering ? 0.12 : 0),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

private struct StrategySearchRow: View {
    let strategy: StrategyFile
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 11) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(KairosTheme.accent.opacity(0.13))
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(KairosTheme.accent)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 1) {
                    Text(strategy.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text(strategy.filename)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
                Text(strategy.isSample ? "示例" : "已导入")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }
            .padding(.horizontal, 10)
            .frame(height: 48)
            .background(
                Color(nsColor: .quaternaryLabelColor).opacity(hovering ? 0.12 : 0),
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
