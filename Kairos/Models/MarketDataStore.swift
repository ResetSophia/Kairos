import Combine
import Foundation

@MainActor
final class MarketDataStore: ObservableObject {
    enum FeedStatus: Equatable {
        case connecting
        case live
        case reconnecting
        case offline
    }

    @Published private(set) var coins: [Coin] = SampleData.coins
    @Published private(set) var status: FeedStatus = .connecting
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var chartPrices: [Double] = []
    @Published private(set) var chartVolumes: [Double] = []
    @Published private(set) var chartLoading = false
    @Published private(set) var chartError: String?

    private let session: URLSession
    private let instruments: [Instrument] = [
        Instrument(id: "btc", symbol: "BTCUSDT"),
        Instrument(id: "eth", symbol: "ETHUSDT"),
        Instrument(id: "sol", symbol: "SOLUSDT"),
        Instrument(id: "link", symbol: "LINKUSDT"),
        Instrument(id: "avax", symbol: "AVAXUSDT"),
        Instrument(id: "doge", symbol: "DOGEUSDT")
    ]

    private var pollingTask: Task<Void, Never>?
    private var socketTasks: [Task<Void, Never>] = []
    private var activeSockets: [String: URLSessionWebSocketTask] = [:]
    private var connectedStreams: Set<String> = []
    private var sparklines: [String: [Double]] = [:]
    private var restIsHealthy = false
    private var hasStarted = false
    private var chartRequestKey: String?

    init(session: URLSession = .shared) {
        self.session = session
    }

    var isConnected: Bool {
        status == .live
    }

    var statusText: String {
        switch status {
        case .connecting:
            return "正在连接 Binance"
        case .live:
            return connectedStreams.isEmpty ? "Binance 轮询" : "Binance 实时"
        case .reconnecting:
            return "正在重连 Binance"
        case .offline:
            return "Binance 离线"
        }
    }

    var transportDetail: String {
        if !connectedStreams.isEmpty {
            return "WebSocket \(connectedStreams.count)/\(instruments.count)"
        }
        if restIsHealthy {
            return "REST 轮询"
        }
        return "等待网络"
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        status = .connecting

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshTickers()
                try? await Task.sleep(nanoseconds: 15_000_000_000)
            }
        }

        for instrument in instruments {
            socketTasks.append(
                Task { [weak self] in
                    await self?.listenToTicker(symbol: instrument.symbol)
                }
            )
        }
    }

    func stop() {
        pollingTask?.cancel()
        pollingTask = nil
        socketTasks.forEach { $0.cancel() }
        socketTasks.removeAll()
        activeSockets.values.forEach { $0.cancel(with: .goingAway, reason: nil) }
        activeSockets.removeAll()
        connectedStreams.removeAll()
        hasStarted = false
    }

    func loadChart(coinID: String, timeframe: String) {
        let request = chartRequest(for: timeframe)
        let key = "\(coinID)-\(timeframe)"
        chartRequestKey = key
        chartLoading = true
        chartError = nil

        Task { [weak self] in
            guard let self else { return }
            do {
                let series = try await Self.fetchKlines(
                    symbol: Self.binanceSymbol(for: coinID),
                    interval: request.interval,
                    limit: request.limit
                )
                guard self.chartRequestKey == key, !Task.isCancelled else { return }
                self.chartPrices = series.closes
                self.chartVolumes = series.quoteVolumes
                self.chartLoading = false
                self.lastUpdated = Date()
            } catch {
                guard self.chartRequestKey == key else { return }
                if error is CancellationError || Task.isCancelled {
                    return
                }
                self.chartPrices = []
                self.chartVolumes = []
                self.chartError = "K 线载入失败，请稍后重试"
                self.chartLoading = false
            }
        }
    }

    private func chartRequest(for timeframe: String) -> (interval: String, limit: Int) {
        switch timeframe {
        case "1H": ("1m", 60)
        case "24H": ("15m", 96)
        case "1W": ("1h", 168)
        case "1M": ("4h", 180)
        default: ("1d", 365)
        }
    }

    private func refreshTickers() async {
        do {
            var components = URLComponents(string: "https://api.binance.com/api/v3/ticker/24hr")!
            let symbols = "[" + instruments.map { "\"\($0.symbol)\"" }.joined(separator: ",") + "]"
            components.queryItems = [URLQueryItem(name: "symbols", value: symbols)]
            guard let url = components.url else {
                throw MarketFeedError.invalidURL
            }

            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            request.setValue("Kairos/1.0", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw MarketFeedError.httpFailure
            }
            let tickers = try JSONDecoder().decode([BinanceTicker].self, from: data)
            tickers.forEach(apply)
            restIsHealthy = true
            lastUpdated = Date()
            refreshConnectionState()

            if sparklines.count < instruments.count {
                await refreshSparklines()
            }
        } catch {
            restIsHealthy = false
            refreshConnectionState()
        }
    }

    private func refreshSparklines() async {
        let instruments = self.instruments
        let results = await withTaskGroup(of: (String, [Double]).self) { group in
            for instrument in instruments {
                group.addTask {
                    guard let series = try? await Self.fetchKlines(
                        symbol: instrument.symbol,
                        interval: "1h",
                        limit: 24
                    ) else {
                        return (instrument.id, [])
                    }
                    return (instrument.id, series.closes)
                }
            }

            var collected: [String: [Double]] = [:]
            for await (id, values) in group where values.count > 1 {
                collected[id] = values
            }
            return collected
        }

        guard !results.isEmpty else { return }
        self.sparklines.merge(results) { _, new in new }
        for instrument in instruments {
            guard let values = self.sparklines[instrument.id] else { continue }
            applySparkline(id: instrument.id, values: values)
        }
    }

    private func listenToTicker(symbol: String) async {
        let streamSymbol = symbol.lowercased()
        while !Task.isCancelled {
            guard let url = URL(string: "wss://stream.binance.com:443/ws/\(streamSymbol)@ticker") else {
                return
            }
            let socket = session.webSocketTask(with: url)
            activeSockets[symbol] = socket
            socket.resume()

            do {
                while !Task.isCancelled {
                    let message = try await socket.receive()
                    let data: Data
                    switch message {
                    case .data(let payload):
                        data = payload
                    case .string(let text):
                        data = Data(text.utf8)
                    @unknown default:
                        continue
                    }
                    let event = try JSONDecoder().decode(BinanceStreamTicker.self, from: data)
                    apply(event.ticker)
                    connectedStreams.insert(symbol)
                    lastUpdated = Date()
                    refreshConnectionState()
                }
            } catch {
                NSLog("Kairos WebSocket \(symbol): \(error.localizedDescription)")
                activeSockets.removeValue(forKey: symbol)
                connectedStreams.remove(symbol)
                socket.cancel(with: .goingAway, reason: nil)
                refreshConnectionState()
                if !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                }
            }
        }
    }

    private func refreshConnectionState() {
        guard hasStarted else { return }
        if !connectedStreams.isEmpty || restIsHealthy {
            status = .live
        } else {
            status = .reconnecting
        }
    }

    private func apply(_ ticker: BinanceTicker) {
        guard
            let instrument = instruments.first(where: { $0.symbol == ticker.symbol }),
            let index = coins.firstIndex(where: { $0.id == instrument.id }),
            let price = Double(ticker.lastPrice),
            let change = Double(ticker.priceChangePercent),
            let quoteVolume = Double(ticker.quoteVolume)
        else {
            return
        }

        let old = coins[index]
        coins[index] = Coin(
            id: old.id,
            name: old.name,
            symbol: old.symbol,
            glyph: old.glyph,
            price: price,
            change: change,
            marketCap: "—",
            volume: lumenCompactUSD(quoteVolume),
            colorA: old.colorA,
            colorB: old.colorB,
            sparkline: sparklines[old.id] ?? old.sparkline,
            high24h: Double(ticker.highPrice),
            low24h: Double(ticker.lowPrice),
            quoteVolume: quoteVolume
        )
    }

    private func applySparkline(id: String, values: [Double]) {
        guard let index = coins.firstIndex(where: { $0.id == id }) else { return }
        let old = coins[index]
        coins[index] = Coin(
            id: old.id,
            name: old.name,
            symbol: old.symbol,
            glyph: old.glyph,
            price: old.price,
            change: old.change,
            marketCap: old.marketCap,
            volume: old.volume,
            colorA: old.colorA,
            colorB: old.colorB,
            sparkline: values,
            high24h: old.high24h,
            low24h: old.low24h,
            quoteVolume: old.quoteVolume
        )
    }

    private static func binanceSymbol(for coinID: String) -> String {
        switch coinID {
        case "btc": "BTCUSDT"
        case "eth": "ETHUSDT"
        case "sol": "SOLUSDT"
        case "link": "LINKUSDT"
        case "avax": "AVAXUSDT"
        case "doge": "DOGEUSDT"
        default: "BTCUSDT"
        }
    }

    private nonisolated static func fetchKlines(
        symbol: String,
        interval: String,
        limit: Int
    ) async throws -> KlineSeries {
        var components = URLComponents(string: "https://api.binance.com/api/v3/klines")!
        components.queryItems = [
            URLQueryItem(name: "symbol", value: symbol),
            URLQueryItem(name: "interval", value: interval),
            URLQueryItem(name: "limit", value: String(limit))
        ]
        guard let url = components.url else {
            throw MarketFeedError.invalidURL
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("Kairos/1.0", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw MarketFeedError.httpFailure
        }
        guard let rows = try JSONSerialization.jsonObject(with: data) as? [[Any]] else {
            throw MarketFeedError.invalidPayload
        }

        var closes: [Double] = []
        var quoteVolumes: [Double] = []
        closes.reserveCapacity(rows.count)
        quoteVolumes.reserveCapacity(rows.count)
        for row in rows {
            guard
                row.count > 7,
                let closeText = row[4] as? String,
                let close = Double(closeText)
            else {
                continue
            }
            closes.append(close)
            if let volumeText = row[7] as? String, let volume = Double(volumeText) {
                quoteVolumes.append(volume)
            } else {
                quoteVolumes.append(0)
            }
        }

        guard closes.count > 1 else {
            throw MarketFeedError.invalidPayload
        }
        return KlineSeries(closes: closes, quoteVolumes: quoteVolumes)
    }
}

private struct Instrument {
    let id: String
    let symbol: String
}

private struct BinanceTicker: Decodable {
    let symbol: String
    let lastPrice: String
    let priceChangePercent: String
    let quoteVolume: String
    let highPrice: String
    let lowPrice: String
}

private struct BinanceStreamTicker: Decodable {
    let symbol: String
    let lastPrice: String
    let priceChangePercent: String
    let quoteVolume: String
    let highPrice: String
    let lowPrice: String

    enum CodingKeys: String, CodingKey {
        case symbol = "s"
        case lastPrice = "c"
        case priceChangePercent = "P"
        case quoteVolume = "q"
        case highPrice = "h"
        case lowPrice = "l"
    }

    var ticker: BinanceTicker {
        BinanceTicker(
            symbol: symbol,
            lastPrice: lastPrice,
            priceChangePercent: priceChangePercent,
            quoteVolume: quoteVolume,
            highPrice: highPrice,
            lowPrice: lowPrice
        )
    }
}

private struct KlineSeries: Sendable {
    let closes: [Double]
    let quoteVolumes: [Double]
}

private enum MarketFeedError: Error {
    case invalidURL
    case httpFailure
    case invalidPayload
}
