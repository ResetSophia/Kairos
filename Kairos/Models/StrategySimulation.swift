import Foundation

enum NativeStrategyRule: String {
    case momentumPulse
    case rangeGuardian
    case meanReversion
}

enum StrategyExecutionKind: Equatable {
    case native
    case pythonScript
    case unsupported
}

struct StrategyParameter: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let value: String
}

struct StrategyAnalysis: Equatable {
    let name: String
    let className: String?
    let symbol: String?
    let timeframe: String?
    let parameters: [StrategyParameter]
    let indicators: [String]
    let subStrategies: [String]
    let executionKind: StrategyExecutionKind
    let nativeRule: NativeStrategyRule?
    let usesNetwork: Bool

    var modeTitle: String {
        switch executionKind {
        case .native: "内置规则回测"
        case .pythonScript: "本地 Python 研究脚本"
        case .unsupported: "仅解析，暂不支持自动回测"
        }
    }
}

enum StrategyReader {
    static func analyze(_ strategy: StrategyFile) -> StrategyAnalysis {
        let code = strategy.code
        let className = firstCapture(#"class\s+([A-Za-z_][A-Za-z0-9_]*)"#, in: code)
        let symbol = firstCapture(#"\bsymbol\s*=\s*["']([^"']+)["']"#, in: code)
            ?? krakenPair(in: code)
        let timeframe = firstCapture(#"\btimeframe\s*=\s*["']([^"']+)["']"#, in: code)
            ?? krakenInterval(in: code)
        let parameters = classParameters(in: code)
        let indicators = findIndicators(in: code)
        let subStrategies = namedResearchStrategies(in: code)
        let usesNetwork = code.contains("urllib.request")
            || code.contains("requests.")
            || code.contains("https://")
            || code.contains("http://")

        let rule = nativeRule(for: code)
        let kind: StrategyExecutionKind
        if rule != nil {
            kind = .native
        } else if className == nil && !subStrategies.isEmpty {
            kind = .pythonScript
        } else if code.contains("lumen.strategy") {
            kind = .unsupported
        } else if className == nil {
            kind = .pythonScript
        } else {
            kind = .unsupported
        }

        return StrategyAnalysis(
            name: strategy.name,
            className: className,
            symbol: symbol,
            timeframe: timeframe,
            parameters: parameters,
            indicators: indicators,
            subStrategies: subStrategies,
            executionKind: kind,
            nativeRule: rule,
            usesNetwork: usesNetwork
        )
    }

    private static func nativeRule(for code: String) -> NativeStrategyRule? {
        if code.contains("history.sma") && code.contains("history.rsi") {
            return .momentumPulse
        }
        if code.contains("lower_band") && code.contains("upper_band") {
            return .rangeGuardian
        }
        if code.contains("z_score") && (code.contains("entry_z_score") || code.contains("exit_z_score")) {
            return .meanReversion
        }
        return nil
    }

    private static func classParameters(in code: String) -> [StrategyParameter] {
        let pattern = #"(?m)^ {4}([A-Za-z_][A-Za-z0-9_]*)\s*=\s*("[^"]*"|'[^']*'|[+-]?\d[\d_]*(?:\.\d+)?)\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsCode = code as NSString
        return regex.matches(in: code, range: NSRange(location: 0, length: nsCode.length)).compactMap { match in
            guard match.numberOfRanges == 3 else { return nil }
            let name = nsCode.substring(with: match.range(at: 1))
            let raw = nsCode.substring(with: match.range(at: 2))
            let value = raw
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
                .replacingOccurrences(of: "_", with: "")
            return StrategyParameter(name: name, value: value)
        }
    }

    private static func findIndicators(in code: String) -> [String] {
        let patterns: [(name: String, pattern: String)] = [
            ("SMA", #"sma\((\d+)\)"#),
            ("EMA", #"ema\([^,\n]+,\s*(\d+)\)"#),
            ("RSI", #"rsi\((\d+)"#),
            ("Z-Score", #"z_score\([^)]*?(\d+)\)"#),
            ("布林带", #"bb\((\d+)\)"#),
            ("唐奇安通道", #"max\(highs\[i-(\d+)"#)
        ]
        var found: [String] = []
        for item in patterns {
            if let value = firstCapture(item.pattern, in: code) {
                let label = "\(item.name)(\(value))"
                if !found.contains(label) {
                    found.append(label)
                }
            }
        }
        if code.contains("statistics.pstdev") {
            found.append("标准差")
        }
        return found
    }

    private static func namedResearchStrategies(in code: String) -> [String] {
        var names: [String] = []
        let runPattern = #"\brun\(\s*"([^"]+)""#
        if let regex = try? NSRegularExpression(pattern: runPattern) {
            let nsCode = code as NSString
            for match in regex.matches(in: code, range: NSRange(location: 0, length: nsCode.length)) {
                let name = nsCode.substring(with: match.range(at: 1))
                if !names.contains(name) {
                    names.append(name)
                }
            }
        }

        for line in code.components(separatedBy: .newlines) where line.contains("print(") {
            guard
                let quote = line.firstIndex(of: "\""),
                let end = line[line.index(after: quote)...].firstIndex(of: "\"")
            else {
                continue
            }
            let content = String(line[line.index(after: quote)..<end])
            guard !content.contains("{name}"), let colon = content.firstIndex(of: ":") else {
                continue
            }
            let candidate = String(content[..<colon]).trimmingCharacters(in: .whitespaces)
            if !candidate.isEmpty,
               !candidate.contains("{"),
               !candidate.contains("同期买入持有"),
               candidate.range(of: #"\p{Han}"#, options: .regularExpression) != nil {
                if !names.contains(candidate) {
                    names.append(candidate)
                }
            }
        }
        return names
    }

    private static func krakenPair(in code: String) -> String? {
        guard let pair = firstCapture(#"pair=([A-Z0-9]+)"#, in: code) else { return nil }
        if pair.hasSuffix("USD"), pair.count > 3 {
            let base = String(pair.dropLast(3))
                .replacingOccurrences(of: "XBT", with: "BTC")
            return "\(base)/USD"
        }
        return pair
    }

    private static func krakenInterval(in code: String) -> String? {
        guard let minutes = firstCapture(#"interval=(\d+)"#, in: code) else { return nil }
        switch minutes {
        case "60": return "1h"
        case "30": return "30m"
        case "15": return "15m"
        case "1440": return "1d"
        default: return "\(minutes)m"
        }
    }

    fileprivate static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsText = text as NSString
        guard
            let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length)),
            match.numberOfRanges > 1
        else {
            return nil
        }
        return nsText.substring(with: match.range(at: 1))
    }
}

enum SimulationPeriod: String, CaseIterable, Identifiable {
    case oneYear = "1年"
    case fiveMonths = "5个月"
    case thirtyDays = "30天"
    case fifteenDays = "15天"
    case twentyFourHours = "24小时"

    var id: String { rawValue }

    var seconds: TimeInterval {
        switch self {
        case .oneYear: 365 * 86_400
        case .fiveMonths: 150 * 86_400
        case .thirtyDays: 30 * 86_400
        case .fifteenDays: 15 * 86_400
        case .twentyFourHours: 86_400
        }
    }

    var krakenInterval: String {
        switch self {
        case .oneYear: "1440"
        case .fiveMonths: "1440"
        case .thirtyDays: "60"
        case .fifteenDays: "30"
        case .twentyFourHours: "5"
        }
    }

    var krakenBars: Int {
        switch self {
        case .oneYear: 365
        case .fiveMonths: 150
        case .thirtyDays: 720
        case .fifteenDays: 720
        case .twentyFourHours: 288
        }
    }
}

struct SimulationSettings {
    var initialCapital: Double
    var allocationPercent: Double
    var feePercent: Double
    var period: SimulationPeriod
}

struct SimulatedTrade: Identifiable {
    let id = UUID()
    let date: Date
    let side: String
    let price: Double
    let quantity: Double
    let value: Double
    let realizedPnL: Double?
}

struct NativeSimulationResult {
    let strategyName: String
    let rule: NativeStrategyRule
    let symbol: String
    let interval: String
    let period: SimulationPeriod
    let barCount: Int
    let initialCapital: Double
    let finalEquity: Double
    let totalReturnPercent: Double
    let maxDrawdownPercent: Double
    let winRatePercent: Double?
    let wins: Int
    let losses: Int
    let isHolding: Bool
    let equityCurve: [Double]
    let trades: [SimulatedTrade]

    var tradeCount: Int { wins + losses }
}

struct ScriptStrategyResult: Identifiable {
    let id = UUID()
    let name: String
    let trades: Int?
    let wins: Int?
    let losses: Int?
    let finalEquity: Double?
    let returnPercent: Double
    let positionNote: String?
    let rawLine: String
}

struct PythonScriptSimulationResult {
    let strategyName: String
    let capitalUsed: Double
    let period: SimulationPeriod
    let periodApplied: Bool
    let strategies: [ScriptStrategyResult]
    let benchmarkReturnPercent: Double?
    let benchmarkPrice: Double?
    let rawOutput: String
    let duration: TimeInterval
    let ranAt: Date
}

enum StrategySimulationError: LocalizedError {
    case invalidCapital
    case unsupportedStrategy
    case invalidSymbol
    case network(String)
    case pythonNotFound
    case scriptFailed(String)
    case scriptTimeout
    case unreadableOutput

    var errorDescription: String? {
        switch self {
        case .invalidCapital:
            return "初始资金必须大于 0"
        case .unsupportedStrategy:
            return "当前内置模拟器还不能识别这类策略规则"
        case .invalidSymbol:
            return "没有从策略中读到可用的交易对"
        case .network(let message):
            return "载入回测行情失败：\(message)"
        case .pythonNotFound:
            return "没有找到可用的系统 Python 3"
        case .scriptFailed(let message):
            return "Python 脚本运行失败：\(message)"
        case .scriptTimeout:
            return "Python 脚本超过 45 秒，已终止"
        case .unreadableOutput:
            return "脚本已结束，但没有输出可识别的策略结果"
        }
    }
}

enum StrategySimulationEngine {
    static func runNative(
        strategy: StrategyFile,
        analysis: StrategyAnalysis,
        settings: SimulationSettings
    ) async throws -> NativeSimulationResult {
        guard settings.initialCapital > 0 else {
            throw StrategySimulationError.invalidCapital
        }
        guard let rule = analysis.nativeRule else {
            throw StrategySimulationError.unsupportedStrategy
        }
        guard let rawSymbol = analysis.symbol else {
            throw StrategySimulationError.invalidSymbol
        }
        let symbol = rawSymbol.replacingOccurrences(of: "/", with: "").uppercased()
        let interval = binanceInterval(analysis.timeframe ?? "1h")
        let bars = try await fetchBars(symbol: symbol, interval: interval, period: settings.period)
        guard bars.count > 60 else {
            throw StrategySimulationError.network("交易所返回的 K 线数量不足")
        }

        let feeRate = max(settings.feePercent, 0) / 100
        let allocation = min(max(settings.allocationPercent / 100, 0.05), 1)
        var cash = settings.initialCapital
        var quantity = 0.0
        var entryCost = 0.0
        var wins = 0
        var losses = 0
        var trades: [SimulatedTrade] = []
        var equityCurve: [Double] = []

        func buy(at index: Int) {
            guard quantity == 0, cash > 0 else { return }
            let budget = cash * allocation
            let fee = budget * feeRate
            let fill = max(budget - fee, 0) / bars[index].close
            guard fill > 0 else { return }
            cash -= budget
            quantity = fill
            entryCost = budget
            trades.append(
                SimulatedTrade(
                    date: bars[index].date,
                    side: "买入",
                    price: bars[index].close,
                    quantity: fill,
                    value: budget,
                    realizedPnL: nil
                )
            )
        }

        func sell(at index: Int) {
            guard quantity > 0 else { return }
            let gross = quantity * bars[index].close
            let fee = gross * feeRate
            let proceeds = gross - fee
            let pnl = proceeds - entryCost
            if pnl > 0 { wins += 1 } else { losses += 1 }
            cash += proceeds
            trades.append(
                SimulatedTrade(
                    date: bars[index].date,
                    side: "卖出",
                    price: bars[index].close,
                    quantity: quantity,
                    value: proceeds,
                    realizedPnL: pnl
                )
            )
            quantity = 0
            entryCost = 0
        }

        switch rule {
        case .momentumPulse:
            let periods = allCaptures(#"sma\((\d+)\)"#, in: strategy.code).compactMap(Int.init)
            let fastPeriod = periods.first ?? 8
            let slowPeriod = periods.dropFirst().first ?? 21
            let rsiPeriod = Int(StrategyReader.firstCapture(#"rsi\((\d+)"#, in: strategy.code) ?? "") ?? 14
            let rsiLimit = Double(StrategyReader.firstCapture(#"rsi\(\d+\)\s*<\s*(\d+)"#, in: strategy.code) ?? "") ?? 68
            let closes = bars.map(\.close)
            let fast = sma(closes, period: fastPeriod)
            let slow = sma(closes, period: slowPeriod)
            let rsiValues = rsi(closes, period: rsiPeriod)

            for index in bars.indices {
                let f = fast[index]
                let s = slow[index]
                let r = rsiValues[index]
                if quantity == 0, f > s, r < rsiLimit {
                    buy(at: index)
                } else if quantity > 0, f < s {
                    sell(at: index)
                }
                equityCurve.append(cash + quantity * bars[index].close)
            }

        case .rangeGuardian:
            let lowerText = StrategyReader.firstCapture(#"lower_band\s*=\s*([0-9][0-9_]*(?:\.[0-9]+)?)"#, in: strategy.code)?
                .replacingOccurrences(of: "_", with: "")
            let upperText = StrategyReader.firstCapture(#"upper_band\s*=\s*([0-9][0-9_]*(?:\.[0-9]+)?)"#, in: strategy.code)?
                .replacingOccurrences(of: "_", with: "")
            let lower = lowerText.flatMap(Double.init)
            let upper = upperText.flatMap(Double.init)
            for index in bars.indices {
                let price = bars[index].close
                if quantity == 0, let lower, price <= lower {
                    buy(at: index)
                } else if quantity > 0, let upper, price >= upper {
                    sell(at: index)
                }
                equityCurve.append(cash + quantity * price)
            }

        case .meanReversion:
            let entry = Double(StrategyReader.firstCapture(#"entry_z_score\s*=\s*([+-]?[0-9.]+)"#, in: strategy.code) ?? "") ?? -1.8
            let exit = Double(StrategyReader.firstCapture(#"exit_z_score\s*=\s*([+-]?[0-9.]+)"#, in: strategy.code) ?? "") ?? 0.4
            let window = Int(StrategyReader.firstCapture(#"window\s*=\s*(\d+)"#, in: strategy.code) ?? "") ?? 48
            let closes = bars.map(\.close)
            for index in bars.indices {
                let z = zScore(closes, index: index, window: window)
                if quantity == 0, let z, z <= entry {
                    buy(at: index)
                } else if quantity > 0, let z, z >= exit {
                    sell(at: index)
                }
                equityCurve.append(cash + quantity * closes[index])
            }
        }

        let finalEquity = cash + quantity * (bars.last?.close ?? 0)
        if equityCurve.isEmpty {
            equityCurve = [settings.initialCapital, finalEquity]
        } else {
            equityCurve[equityCurve.count - 1] = finalEquity
        }
        let totalReturn = (finalEquity / settings.initialCapital - 1) * 100
        let closedTrades = wins + losses
        let winRate = closedTrades > 0 ? Double(wins) / Double(closedTrades) * 100 : nil

        return NativeSimulationResult(
            strategyName: strategy.name,
            rule: rule,
            symbol: rawSymbol,
            interval: interval,
            period: settings.period,
            barCount: bars.count,
            initialCapital: settings.initialCapital,
            finalEquity: finalEquity,
            totalReturnPercent: totalReturn,
            maxDrawdownPercent: maxDrawdown(equityCurve),
            winRatePercent: winRate,
            wins: wins,
            losses: losses,
            isHolding: quantity > 0,
            equityCurve: equityCurve,
            trades: trades
        )
    }

    private static func binanceInterval(_ timeframe: String) -> String {
        switch timeframe {
        case "1m", "5m", "15m", "30m", "1h", "2h", "4h", "6h", "8h", "12h", "1d", "1w": timeframe
        default: "1h"
        }
    }

    private static func fetchBars(
        symbol: String,
        interval: String,
        period: SimulationPeriod
    ) async throws -> [BacktestBar] {
        let intervalSeconds = intervalSeconds(interval)
        let wanted = min(max(Int(period.seconds / intervalSeconds) + 1, 50), 40_000)
        var endTime = Int(Date().timeIntervalSince1970 * 1_000)
        var pages: [[BacktestBar]] = []
        var fetched = 0

        while fetched < wanted {
            let limit = min(1_000, wanted - fetched)
            var components = URLComponents(string: "https://api.binance.com/api/v3/klines")!
            components.queryItems = [
                URLQueryItem(name: "symbol", value: symbol),
                URLQueryItem(name: "interval", value: interval),
                URLQueryItem(name: "limit", value: String(limit)),
                URLQueryItem(name: "endTime", value: String(endTime))
            ]
            guard let url = components.url else {
                throw StrategySimulationError.network("无效地址")
            }
            var request = URLRequest(url: url)
            request.timeoutInterval = 15
            request.setValue("Kairos/1.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw StrategySimulationError.network("Binance 返回错误")
            }
            guard let rows = try JSONSerialization.jsonObject(with: data) as? [[Any]] else {
                throw StrategySimulationError.network("K 线格式无效")
            }

            let page = rows.compactMap { row -> BacktestBar? in
                guard
                    row.count > 4,
                    let openTime = (row[0] as? NSNumber)?.doubleValue,
                    let high = Double(String(describing: row[2])),
                    let low = Double(String(describing: row[3])),
                    let close = Double(String(describing: row[4]))
                else {
                    return nil
                }
                return BacktestBar(
                    date: Date(timeIntervalSince1970: openTime / 1_000),
                    high: high,
                    low: low,
                    close: close
                )
            }
            guard let first = page.first, let firstOpen = rows.first.flatMap({ ($0.first as? NSNumber)?.intValue }) else {
                break
            }
            pages.append(page)
            fetched += page.count
            if page.count < limit {
                break
            }
            endTime = firstOpen - 1
            if first.date.timeIntervalSince1970 <= 0 {
                break
            }
        }

        return pages.reversed().flatMap { $0 }
    }

    private static func intervalSeconds(_ interval: String) -> TimeInterval {
        guard let unit = interval.last, let value = Double(interval.dropLast()) else {
            return 3_600
        }
        switch unit {
        case "m": return value * 60
        case "h": return value * 3_600
        case "d": return value * 86_400
        case "w": return value * 604_800
        default: return 3_600
        }
    }

    private static func sma(_ values: [Double], period: Int) -> [Double] {
        guard period > 0 else { return values }
        var output = Array(repeating: values.first ?? 0, count: values.count)
        guard values.count >= period else { return output }
        var running = 0.0
        for index in values.indices {
            running += values[index]
            if index >= period { running -= values[index - period] }
            if index >= period - 1 { output[index] = running / Double(period) }
        }
        return output
    }

    private static func rsi(_ values: [Double], period: Int) -> [Double] {
        var output = Array(repeating: 50.0, count: values.count)
        guard period > 0, values.count > period else { return output }
        for index in period..<values.count {
            var gains = 0.0
            var losses = 0.0
            for offset in (index - period + 1)...index {
                let delta = values[offset] - values[offset - 1]
                gains += max(delta, 0)
                losses += max(-delta, 0)
            }
            let averageGain = gains / Double(period)
            let averageLoss = losses / Double(period)
            output[index] = averageLoss == 0 ? 100 : 100 - 100 / (1 + averageGain / averageLoss)
        }
        return output
    }

    private static func zScore(_ values: [Double], index: Int, window: Int) -> Double? {
        guard window > 1, index + 1 >= window else { return nil }
        let slice = Array(values[(index - window + 1)...index])
        let mean = slice.reduce(0, +) / Double(window)
        let variance = slice.map { pow($0 - mean, 2) }.reduce(0, +) / Double(window)
        let deviation = sqrt(variance)
        guard deviation > 0 else { return 0 }
        return (values[index] - mean) / deviation
    }

    private static func maxDrawdown(_ equity: [Double]) -> Double {
        var peak = equity.first ?? 0
        var maximum = 0.0
        for value in equity {
            peak = max(peak, value)
            guard peak > 0 else { continue }
            maximum = max(maximum, (peak - value) / peak)
        }
        return maximum * 100
    }

    private static func allCaptures(_ pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsText = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: nsText.length)).map {
            nsText.substring(with: $0.range(at: 1))
        }
    }
}

private struct BacktestBar {
    let date: Date
    let high: Double
    let low: Double
    let close: Double
}

enum PythonScriptRunner {
    static func run(
        strategy: StrategyFile,
        initialCapital: Double,
        period: SimulationPeriod = .thirtyDays
    ) async throws -> PythonScriptSimulationResult {
        guard initialCapital > 0 else {
            throw StrategySimulationError.invalidCapital
        }
        let pythonPath = ["/usr/bin/python3", "/opt/homebrew/bin/python3"]
            .first(where: { FileManager.default.isExecutableFile(atPath: $0) })
        guard let pythonPath else {
            throw StrategySimulationError.pythonNotFound
        }

        let capitalAdapted = adaptCapital(in: strategy.code, to: initialCapital)
        let periodAdapted = adaptPeriod(in: capitalAdapted, to: period)
        let scriptURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("lumen-strategy-\(UUID().uuidString).py")
        try periodAdapted.source.write(to: scriptURL, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(at: scriptURL) }

        let started = Date()
        let output = try await runProcess(
            pythonPath: pythonPath,
            scriptURL: scriptURL
        )
        let duration = Date().timeIntervalSince(started)
        let parsed = parseOutput(output, capital: initialCapital)

        return PythonScriptSimulationResult(
            strategyName: strategy.name,
            capitalUsed: initialCapital,
            period: period,
            periodApplied: periodAdapted.applied,
            strategies: parsed.strategies,
            benchmarkReturnPercent: parsed.benchmarkReturn,
            benchmarkPrice: parsed.benchmarkPrice,
            rawOutput: output,
            duration: duration,
            ranAt: Date()
        )
    }

    /// The bundled four-strategy research example hard-codes 100,000 USDT and
    /// 10,000 per grid. For that known pattern, adapt the temporary execution
    /// copy to the account value selected in the UI; the imported source is
    /// never modified.
    static func adaptCapital(in source: String, to capital: Double) -> String {
        guard
            let defaultText = StrategyReader.firstCapture(#"cash\s*=\s*([0-9]+(?:\.[0-9]+)?)"#, in: source),
            let defaultValue = Double(defaultText),
            defaultValue > 0,
            abs(defaultValue - capital) > 0.001
        else {
            return source
        }

        var adapted = replaceNumericToken(in: source, token: defaultText, with: capital)
        if source.contains("网格"), source.contains("10000") {
            let gridTicket = defaultValue * 0.1
            adapted = replaceNumericToken(
                in: adapted,
                token: String(format: "%.0f", gridTicket),
                with: capital * 0.1,
                integerStyle: true
            )
        }
        return adapted
    }

    /// The four-strategy research example retrieves Kraken OHLC candles.
    /// Switch only that URL's interval in the temporary execution copy so the
    /// selected simulation window is actually reflected in its results.
    static func adaptPeriod(
        in source: String,
        to period: SimulationPeriod
    ) -> (source: String, applied: Bool) {
        guard source.contains("api.kraken.com/0/public/OHLC"), source.contains("XXBTZUSD") else {
            return (source, false)
        }
        let pattern = #"(interval=)(\d+)"#
        let rowPattern = #"rows\s*=\s*d\s*\[\s*['"]result['"]\s*\]\s*\[\s*['"]XXBTZUSD['"]\s*\]"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern),
            let rowRegex = try? NSRegularExpression(pattern: rowPattern)
        else {
            return (source, false)
        }
        let range = NSRange(location: 0, length: (source as NSString).length)
        let intervalAdapted = regex.stringByReplacingMatches(
            in: source,
            range: range,
            withTemplate: "interval=\(period.krakenInterval)"
        )
        guard rowRegex.firstMatch(
            in: intervalAdapted,
            range: NSRange(location: 0, length: (intervalAdapted as NSString).length)
        ) != nil else {
            return (intervalAdapted, false)
        }
        let adapted = rowRegex.stringByReplacingMatches(
            in: intervalAdapted,
            range: NSRange(location: 0, length: (intervalAdapted as NSString).length),
            withTemplate: "rows=d['result']['XXBTZUSD'][-\(period.krakenBars):]"
        )
        return (adapted, true)
    }

    private static func replaceNumericToken(
        in source: String,
        token: String,
        with value: Double,
        integerStyle: Bool = false
    ) -> String {
        let escaped = NSRegularExpression.escapedPattern(for: token)
        let pattern = "(?<![0-9.])\(escaped)(?:\\.0*)?(?![0-9.])"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return source }
        let replacement = integerStyle
            ? String(format: "%.0f", value)
            : String(format: "%.2f", value)
        return regex.stringByReplacingMatches(
            in: source,
            range: NSRange(location: 0, length: (source as NSString).length),
            withTemplate: replacement
        )
    }

    private static func runProcess(
        pythonPath: String,
        scriptURL: URL
    ) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let stdout = Pipe()
            let stderr = Pipe()
            let gate = ResumeGate()

            if FileManager.default.isExecutableFile(atPath: "/usr/bin/sandbox-exec") {
                process.executableURL = URL(fileURLWithPath: "/usr/bin/sandbox-exec")
                process.arguments = [
                    "-p", "(version 1)(allow default)(deny file-write*)",
                    pythonPath, "-I", "-B", "-u", scriptURL.path
                ]
            } else {
                process.executableURL = URL(fileURLWithPath: pythonPath)
                process.arguments = ["-I", "-B", "-u", scriptURL.path]
            }
            process.currentDirectoryURL = scriptURL.deletingLastPathComponent()
            process.environment = [
                "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
                "PYTHONDONTWRITEBYTECODE": "1",
                "PYTHONIOENCODING": "utf-8"
            ]
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = stdout
            process.standardError = stderr

            process.terminationHandler = { finished in
                let outData = stdout.fileHandleForReading.readDataToEndOfFile()
                let errData = stderr.fileHandleForReading.readDataToEndOfFile()
                let outText = String(decoding: outData, as: UTF8.self)
                let errText = String(decoding: errData, as: UTF8.self)
                guard gate.claim() else { return }
                if finished.terminationStatus == 0 {
                    continuation.resume(returning: outText)
                } else {
                    let message = errText.trimmingCharacters(in: .whitespacesAndNewlines)
                    continuation.resume(
                        throwing: StrategySimulationError.scriptFailed(
                            message.isEmpty ? "退出码 \(finished.terminationStatus)" : message
                        )
                    )
                }
            }

            do {
                try process.run()
            } catch {
                if gate.claim() {
                    continuation.resume(throwing: StrategySimulationError.scriptFailed(error.localizedDescription))
                }
                return
            }

            DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 45) {
                guard process.isRunning, gate.claim() else { return }
                process.terminate()
                continuation.resume(throwing: StrategySimulationError.scriptTimeout)
            }
        }
    }

    private static func parseOutput(
        _ output: String,
        capital: Double
    ) -> (
        strategies: [ScriptStrategyResult],
        benchmarkReturn: Double?,
        benchmarkPrice: Double?
    ) {
        var strategies: [ScriptStrategyResult] = []
        var benchmarkReturn: Double?
        var benchmarkPrice: Double?

        for line in output.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            if trimmed.contains("同期买入持有") {
                benchmarkReturn = Double(StrategyReader.firstCapture(#"同期买入持有\s*([+-]?\d+(?:\.\d+)?)%"#, in: trimmed) ?? "")
                benchmarkPrice = Double(StrategyReader.firstCapture(#"最新价\s*([0-9.,]+)"#, in: trimmed)?.replacingOccurrences(of: ",", with: "") ?? "")
                continue
            }

            guard
                let colon = trimmed.firstIndex(of: ":"),
                let returnText = StrategyReader.firstCapture(#"收益\s*([+-]?\d+(?:\.\d+)?)%"#, in: trimmed),
                let returnPercent = Double(returnText)
            else {
                continue
            }
            let name = String(trimmed[..<colon]).trimmingCharacters(in: .whitespaces)
            let trades = Int(StrategyReader.firstCapture(#"交易\s*(\d+)\s*笔"#, in: trimmed) ?? "")
            let wins = Int(StrategyReader.firstCapture(#"胜\s*(\d+)"#, in: trimmed) ?? "")
            let losses = Int(StrategyReader.firstCapture(#"负\s*(\d+)"#, in: trimmed) ?? "")
            let finalEquity = Double(StrategyReader.firstCapture(#"期末\s*([0-9]+(?:\.[0-9]+)?)"#, in: trimmed) ?? "")
            let position: String?
            if trimmed.contains("持仓中") {
                position = "持仓中"
            } else if let lots = StrategyReader.firstCapture(#"持仓\s*(\d+)\s*格"#, in: trimmed) {
                position = "持仓 \(lots) 格"
            } else if trimmed.contains("空仓") {
                position = "空仓"
            } else {
                position = nil
            }

            strategies.append(
                ScriptStrategyResult(
                    name: name,
                    trades: trades,
                    wins: wins,
                    losses: losses,
                    finalEquity: finalEquity,
                    returnPercent: returnPercent,
                    positionNote: position,
                    rawLine: trimmed
                )
            )
        }
        return (strategies, benchmarkReturn, benchmarkPrice)
    }
}

private final class ResumeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var used = false

    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !used else { return false }
        used = true
        return true
    }
}
