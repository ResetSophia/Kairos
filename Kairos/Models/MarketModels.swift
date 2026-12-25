import SwiftUI

func lumenUSD(_ value: Double, fractionDigits: Int = 2) -> String {
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US")
    formatter.numberStyle = .currency
    formatter.currencyCode = "USD"
    formatter.currencySymbol = "$"
    formatter.minimumFractionDigits = fractionDigits
    formatter.maximumFractionDigits = fractionDigits
    formatter.usesGroupingSeparator = true
    return formatter.string(from: NSNumber(value: value)) ?? String(format: "$%.*f", fractionDigits, value)
}

func lumenCompactUSD(_ value: Double) -> String {
    let absolute = abs(value)
    let sign = value < 0 ? "-" : ""
    switch absolute {
    case 1_000_000_000_000...:
        return String(format: "%@$%.2fT", sign, absolute / 1_000_000_000_000)
    case 1_000_000_000...:
        return String(format: "%@$%.2fB", sign, absolute / 1_000_000_000)
    case 1_000_000...:
        return String(format: "%@$%.2fM", sign, absolute / 1_000_000)
    case 1_000...:
        return String(format: "%@$%.2fK", sign, absolute / 1_000)
    default:
        return lumenUSD(value)
    }
}

enum AppSection: String, CaseIterable, Identifiable {
    case overview
    case markets
    case strategies

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .overview: "市场总览"
        case .markets: "实时行情"
        case .strategies: "策略工坊"
        }
    }

    var subtitle: String {
        switch self {
        case .overview: "你的市场，一眼看清。"
        case .markets: "在所有资产之间，找到方向。"
        case .strategies: "把交易想法，写进市场节奏。"
        }
    }

    var icon: String {
        switch self {
        case .overview: "square.grid.2x2.fill"
        case .markets: "chart.line.uptrend.xyaxis"
        case .strategies: "chevron.left.forwardslash.chevron.right"
        }
    }
}

enum OverviewSubsection: String, CaseIterable, Identifiable {
    case comparison
    case settings

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .comparison: "策略对比"
        case .settings: "模拟设置"
        }
    }

    var icon: String {
        switch self {
        case .comparison: "chart.bar.xaxis"
        case .settings: "slider.horizontal.3"
        }
    }
}

struct Coin: Identifiable {
    let id: String
    let name: String
    let symbol: String
    let glyph: String
    let price: Double
    let change: Double
    let marketCap: String
    let volume: String
    let colorA: Color
    let colorB: Color
    let sparkline: [Double]
    var high24h: Double? = nil
    var low24h: Double? = nil
    var quoteVolume: Double? = nil

    var formattedPrice: String {
        if price < 1 {
            return lumenUSD(price, fractionDigits: 4)
        }
        return lumenUSD(price)
    }

    var formattedChange: String {
        String(format: "%@%.2f%%", change >= 0 ? "+" : "", change)
    }
}

struct StrategyFile: Identifiable, Codable, Equatable {
    let id: UUID
    let name: String
    let filename: String
    let code: String
    let status: String
    let isSample: Bool
    let importedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        filename: String,
        code: String,
        status: String,
        isSample: Bool,
        importedAt: Date
    ) {
        self.id = id
        self.name = name
        self.filename = filename
        self.code = code
        self.status = status
        self.isSample = isSample
        self.importedAt = importedAt
    }

    var lineCount: Int {
        max(code.components(separatedBy: .newlines).count, 1)
    }
}

enum StrategyStorage {
    private static let folderName = "Kairos"
    private static let legacyFolderName = "LumenMarkets"
    private static let fileName = "imported-strategies.json"

    private static var fileURL: URL? {
        storageURL(folder: folderName)
    }

    private static var legacyFileURL: URL? {
        storageURL(folder: legacyFolderName)
    }

    private static func storageURL(folder: String) -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(fileName)
    }

    static func loadImported() -> [StrategyFile] {
        if let fileURL, let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode([StrategyFile].self, from: data) {
            return decoded.filter { !$0.isSample }
        }
        if let legacyFileURL, let data = try? Data(contentsOf: legacyFileURL),
           let decoded = try? JSONDecoder().decode([StrategyFile].self, from: data) {
            let imported = decoded.filter { !$0.isSample }
            save(imported)
            return imported
        }
        return []
    }

    static func save(_ strategies: [StrategyFile]) {
        guard let fileURL else { return }
        let imported = strategies.filter { !$0.isSample }
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(imported)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Kairos: unable to persist imported strategies: \(error.localizedDescription)")
        }
    }
}

enum SampleData {
    static let coins: [Coin] = [
        Coin(
            id: "btc", name: "Bitcoin", symbol: "BTC", glyph: "₿",
            price: 67_842.19, change: 2.84, marketCap: "$1.34T", volume: "$38.2B",
            colorA: Color(hex: 0xFFB347), colorB: Color(hex: 0xF97316),
            sparkline: [52, 49, 53, 51, 56, 54, 60, 58, 64, 61, 67, 72, 69, 75, 79, 82]
        ),
        Coin(
            id: "eth", name: "Ethereum", symbol: "ETH", glyph: "◆",
            price: 3_512.90, change: -0.62, marketCap: "$422.1B", volume: "$17.8B",
            colorA: Color(hex: 0x9CA3FF), colorB: Color(hex: 0x6471F1),
            sparkline: [74, 76, 71, 73, 69, 72, 68, 65, 69, 66, 63, 65, 61, 63, 60, 59]
        ),
        Coin(
            id: "sol", name: "Solana", symbol: "SOL", glyph: "S",
            price: 172.43, change: 5.76, marketCap: "$79.6B", volume: "$5.4B",
            colorA: Color(hex: 0x9AF15B), colorB: Color(hex: 0x14C8B8),
            sparkline: [35, 39, 37, 43, 42, 49, 47, 54, 58, 55, 63, 68, 66, 72, 79, 86]
        ),
        Coin(
            id: "link", name: "Chainlink", symbol: "LINK", glyph: "⬡",
            price: 18.27, change: 1.14, marketCap: "$11.2B", volume: "$682M",
            colorA: Color(hex: 0x58B8FF), colorB: Color(hex: 0x3769F5),
            sparkline: [48, 50, 47, 52, 50, 54, 53, 57, 55, 58, 56, 60, 62, 61, 64, 66]
        ),
        Coin(
            id: "avax", name: "Avalanche", symbol: "AVAX", glyph: "▲",
            price: 39.68, change: -1.21, marketCap: "$16.1B", volume: "$791M",
            colorA: Color(hex: 0xFF7B86), colorB: Color(hex: 0xE8415A),
            sparkline: [64, 62, 65, 60, 63, 59, 61, 56, 58, 54, 56, 52, 50, 52, 48, 46]
        ),
        Coin(
            id: "doge", name: "Dogecoin", symbol: "DOGE", glyph: "Ð",
            price: 0.1642, change: 3.12, marketCap: "$23.8B", volume: "$1.9B",
            colorA: Color(hex: 0xE8D37B), colorB: Color(hex: 0xB89B2F),
            sparkline: [42, 45, 41, 47, 46, 51, 49, 55, 52, 58, 56, 60, 64, 61, 67, 71]
        )
    ]

    static let btcSeries: [Double] = [
        61_840, 62_420, 61_980, 62_860, 63_310, 62_940, 63_720, 64_180,
        63_860, 64_920, 65_510, 65_090, 65_870, 66_320, 65_980, 66_840,
        67_190, 66_760, 67_480, 67_040, 67_720, 68_390, 67_980, 68_520,
        68_910, 68_440, 69_160, 68_780, 69_430, 69_920, 69_510, 70_180,
        70_820, 70_460, 71_090, 70_640, 71_320, 71_860, 71_410, 72_260
    ]

    static let btcVolume: [Double] = [
        42, 58, 47, 63, 51, 72, 66, 54, 69, 82, 61, 75, 58, 88, 71, 65,
        92, 74, 68, 84, 63, 79, 95, 72, 88, 67, 76, 93, 81, 70, 86, 78,
        64, 91, 83, 73, 97, 79, 85, 94
    ]

    static let initialStrategies: [StrategyFile] = [
        StrategyFile(
            name: "Momentum Pulse",
            filename: "momentum_pulse.py",
            code: """
            # Kairos example strategy · paper research only
            from lumen.strategy import Strategy

            class MomentumPulse(Strategy):
                symbol = "BTC/USDT"
                timeframe = "1h"
                lookback = 24
                risk_per_trade = 0.015

                def on_bar(self, bar, history):
                    fast = history.sma(8)
                    slow = history.sma(21)
                    if fast > slow and history.rsi(14) < 68:
                        self.signal("LONG", confidence=0.72)
                    elif fast < slow:
                        self.signal("CLOSE")
            """,
            status: "示例草稿",
            isSample: true,
            importedAt: Date()
        ),
        StrategyFile(
            name: "Range Guardian",
            filename: "range_guardian.py",
            code: """
            # Kairos example strategy · paper research only
            from lumen.strategy import Strategy

            class RangeGuardian(Strategy):
                symbol = "ETH/USDT"
                timeframe = "15m"
                lower_band = 2_980
                upper_band = 3_620

                def on_bar(self, bar, history):
                    if bar.close <= self.lower_band:
                        self.signal("ACCUMULATE")
                    elif bar.close >= self.upper_band:
                        self.signal("TAKE_PROFIT")
            """,
            status: "示例草稿",
            isSample: true,
            importedAt: Date().addingTimeInterval(-86_400)
        )
    ]

    static let flows = [
        FlowMetric(title: "现货净流入", value: "+$184.2M", positive: true, width: 0.78),
        FlowMetric(title: "永续资金费率", value: "0.0112%", positive: true, width: 0.62),
        FlowMetric(title: "多空账户比", value: "1.84", positive: true, width: 0.71),
        FlowMetric(title: "期权隐含波动", value: "54.6%", positive: false, width: 0.48)
    ]
}

struct FlowMetric: Identifiable {
    let id = UUID()
    let title: String
    let value: String
    let positive: Bool
    let width: CGFloat
}
