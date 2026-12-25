import SwiftUI

struct StrategySimulationPanel: View {
    @EnvironmentObject private var preferences: AppPreferences
    let strategy: StrategyFile?
    var availableStrategies: [StrategyFile] = []
    var selectedStrategyID: Binding<UUID?>? = nil
    var subsection: Binding<OverviewSubsection>? = nil

    @AppStorage("simulation.initialCapital") private var initialCapital = 100_000.0
    @AppStorage("simulation.allocationPercent") private var allocationPercent = 50.0
    @AppStorage("simulation.feePercent") private var feePercent = 0.1
    @AppStorage("simulation.period") private var periodRaw = SimulationPeriod.thirtyDays.rawValue

    @State private var nativeResult: NativeSimulationResult?
    @State private var scriptResult: PythonScriptSimulationResult?
    @State private var errorMessage: String?
    @State private var isRunning = false
    @State private var showExecutionWarning = false

    private var analysis: StrategyAnalysis? {
        strategy.map(StrategyReader.analyze)
    }

    private var periodBinding: Binding<SimulationPeriod> {
        Binding(
            get: { SimulationPeriod(rawValue: periodRaw) ?? .thirtyDays },
            set: { periodRaw = $0.rawValue }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let strategy, let analysis {
                header(analysis)

                if let subsection {
                    Group {
                        switch subsection.wrappedValue {
                        case .comparison:
                            comparisonContent(analysis: analysis, subsection: subsection)
                        case .settings:
                            settingsContent(strategy: strategy, analysis: analysis)
                        }
                    }
                    .transaction { $0.animation = nil }
                } else {
                    settingsContent(strategy: strategy, analysis: analysis)

                    if let nativeResult {
                        DividerGlow()
                        NativeSimulationResultView(result: nativeResult)
                    }

                    if let scriptResult {
                        DividerGlow()
                        PythonSimulationResultView(result: scriptResult)
                    }
                }
            } else {
                VStack(spacing: 9) {
                    Image(systemName: "play.circle")
                        .font(.system(size: 26, weight: .light))
                        .foregroundStyle(KairosTheme.textTertiary)
                    Text("选择一份策略后开始读取与模拟")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
            }
        }
        .padding(20)
        .lumenPanel(radius: 20)
        .onChange(of: strategy?.id) { _, _ in
            nativeResult = nil
            scriptResult = nil
            errorMessage = nil
        }
        .alert("运行本地 Python 策略？", isPresented: $showExecutionWarning) {
            Button("取消", role: .cancel) {}
            Button("运行模拟") {
                executeSimulation()
            }
        } message: {
            Text("脚本将在本机由系统 Python 运行，可以访问网络；应用会在临时副本中执行并禁止写入文件。只运行你信任的 .py 来源。")
        }
    }

    @ViewBuilder
    private func settingsContent(strategy: StrategyFile, analysis: StrategyAnalysis) -> some View {
        HStack(alignment: .top, spacing: 16) {
            StrategyReadingSummary(analysis: analysis)
                .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(KairosTheme.hairline)
                .frame(width: 1)

            SimulationAssetControls(
                kind: analysis.executionKind,
                initialCapital: $initialCapital,
                allocationPercent: $allocationPercent,
                feePercent: $feePercent,
                period: periodBinding
            )
            .frame(width: 318)

            Rectangle()
                .fill(KairosTheme.hairline)
                .frame(width: 1)

            runColumn(strategy: strategy, analysis: analysis)
                .frame(width: 238)
        }
        .fixedSize(horizontal: false, vertical: true)

        if let errorMessage {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(KairosTheme.coral)
                Text(errorMessage)
                    .font(.system(size: 12))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .textSelection(.enabled)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(KairosTheme.coral.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    @ViewBuilder
    private func comparisonContent(
        analysis: StrategyAnalysis,
        subsection: Binding<OverviewSubsection>
    ) -> some View {
        if isRunning {
            VStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("正在读取 \(periodBinding.wrappedValue.rawValue) 行情并运行模拟…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 34)
        } else if let scriptResult {
            PythonSimulationResultView(result: scriptResult)
        } else if let nativeResult {
            NativeSimulationResultView(result: nativeResult)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("等待运行")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(KairosTheme.textPrimary)
                        Text("在模拟设置中选择资产与回测区间，结果会按策略并排显示在这里。")
                            .font(.system(size: 11.5))
                            .foregroundStyle(KairosTheme.textSecondary)
                    }
                    Spacer()
                    Button("打开模拟设置") {
                        subsection.wrappedValue = .settings
                    }
                    .buttonStyle(.bordered)
                    .tint(KairosTheme.accent)
                }

                HStack(spacing: 8) {
                    if !analysis.subStrategies.isEmpty {
                        ForEach(Array(analysis.subStrategies.enumerated()), id: \.offset) { index, name in
                            VStack(alignment: .leading, spacing: 5) {
                                Text(String(format: "%02d", index + 1))
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(KairosTheme.textTertiary)
                                Text(name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(KairosTheme.textSecondary)
                                    .lineLimit(1)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                Color(nsColor: .quaternaryLabelColor).opacity(0.065),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                        }
                    } else {
                        Label(
                            analysis.name,
                            systemImage: analysis.executionKind == .native
                            ? "waveform.path.ecg"
                            : "doc.text"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                    }
                }
            }
        }
    }

    private func header(_ analysis: StrategyAnalysis) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("读取与模拟")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                Text("读取策略结构，设置模拟资产，再使用本地行情验证结果。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(KairosTheme.textSecondary)
            }

            Spacer()

            if analysis.usesNetwork {
                Label("运行时访问网络", systemImage: "network")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }

            if let selectedStrategyID, !availableStrategies.isEmpty {
                Picker("选择策略", selection: selectedStrategyID) {
                    ForEach(availableStrategies) { strategy in
                        Text(strategy.name)
                            .tag(Optional(strategy.id))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(width: 174)
            }

            Text(analysis.modeTitle)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(KairosTheme.accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(KairosTheme.accent.opacity(0.10), in: Capsule())
        }
    }

    private func runColumn(strategy: StrategyFile, analysis: StrategyAnalysis) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("本地模拟")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(KairosTheme.textPrimary)

            Text(runDescription(for: analysis.executionKind))
                .font(.system(size: 11))
                .foregroundStyle(KairosTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                requestRun(analysis)
            } label: {
                HStack(spacing: 7) {
                    if isRunning {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .bold))
                    }
                    Text(isRunning ? "模拟中…" : buttonTitle(for: analysis.executionKind))
                        .font(.system(size: 12.5, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 34)
            }
            .buttonStyle(.borderedProminent)
            .tint(KairosTheme.accent)
            .disabled(isRunning || analysis.executionKind == .unsupported || initialCapital <= 0)

            Text("模拟不会下单，也不会修改导入的原始 .py 文件。")
                .font(.system(size: 10.5))
                .foregroundStyle(KairosTheme.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func buttonTitle(for kind: StrategyExecutionKind) -> String {
        switch kind {
        case .native: "开始模拟"
        case .pythonScript: "运行本地 Python"
        case .unsupported: "暂不支持模拟"
        }
    }

    private func runDescription(for kind: StrategyExecutionKind) -> String {
        switch kind {
        case .native:
            return "读取 Binance 最近 1,000 根 K 线，按策略参数执行纸面交易。"
        case .pythonScript:
            return "运行研究脚本并读取它打印的各子策略结果；初始资金会在临时副本中按比例替换。"
        case .unsupported:
            return "已读取类名、参数和指标，但当前安全模拟器还不能解释这套交易规则。"
        }
    }

    private func requestRun(_ analysis: StrategyAnalysis) {
        guard !isRunning else { return }
        if analysis.executionKind == .pythonScript && preferences.confirmBeforePythonRun {
            showExecutionWarning = true
        } else {
            executeSimulation()
        }
    }

    private func executeSimulation() {
        guard let strategy, let analysis else { return }
        isRunning = true
        errorMessage = nil
        nativeResult = nil
        scriptResult = nil
        let selectedPeriod = periodBinding.wrappedValue

        Task {
            do {
                let settings = SimulationSettings(
                    initialCapital: initialCapital,
                    allocationPercent: allocationPercent,
                    feePercent: feePercent,
                    period: selectedPeriod
                )
                switch analysis.executionKind {
                case .native:
                    nativeResult = try await StrategySimulationEngine.runNative(
                        strategy: strategy,
                        analysis: analysis,
                        settings: settings
                    )
                case .pythonScript:
                    scriptResult = try await PythonScriptRunner.run(
                        strategy: strategy,
                        initialCapital: initialCapital,
                        period: selectedPeriod
                    )
                case .unsupported:
                    throw StrategySimulationError.unsupportedStrategy
                }
                if let subsection {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        subsection.wrappedValue = .comparison
                    }
                }
            } catch {
                errorMessage = error.localizedDescription
            }
            isRunning = false
        }
    }
}

private struct StrategyReadingSummary: View {
    let analysis: StrategyAnalysis

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            HStack {
                Text("策略读取")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                Spacer()
                if let className = analysis.className {
                    Text(className)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
            }

            HStack(spacing: 7) {
                if let symbol = analysis.symbol {
                    ReadChip(icon: "bitcoinsign.circle", text: symbol)
                }
                if let timeframe = analysis.timeframe {
                    ReadChip(icon: "clock", text: timeframe)
                }
                ForEach(analysis.indicators.prefix(3), id: \.self) { indicator in
                    ReadChip(icon: "waveform.path.ecg", text: indicator)
                }
            }

            if !analysis.subStrategies.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Text("脚本内识别到 \(analysis.subStrategies.count) 个策略")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), alignment: .leading),
                            GridItem(.flexible(), alignment: .leading)
                        ],
                        spacing: 5
                    ) {
                        ForEach(Array(analysis.subStrategies.enumerated()), id: \.offset) { index, name in
                            HStack(spacing: 5) {
                                Text(String(format: "%02d", index + 1))
                                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(KairosTheme.textTertiary)
                                Text(name)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(KairosTheme.textPrimary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            } else if !analysis.parameters.isEmpty {
                LazyVGrid(
                    columns: [
                        GridItem(.adaptive(minimum: 92), spacing: 8)
                    ],
                    alignment: .leading,
                    spacing: 7
                ) {
                    ForEach(analysis.parameters.prefix(8)) { parameter in
                        VStack(alignment: .leading, spacing: 1) {
                            Text(parameter.name)
                                .font(.system(size: 9.5, design: .monospaced))
                                .foregroundStyle(KairosTheme.textTertiary)
                                .lineLimit(1)
                            Text(parameter.value)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(KairosTheme.textPrimary)
                                .lineLimit(1)
                        }
                    }
                }
            } else {
                Text("这是独立研究脚本；运行后将从输出中拆分各子策略的结果。")
                    .font(.system(size: 11))
                    .foregroundStyle(KairosTheme.textSecondary)
            }
        }
    }
}

private struct ReadChip: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .semibold))
            Text(text)
                .font(.system(size: 10.5, weight: .medium))
                .lineLimit(1)
        }
        .foregroundStyle(KairosTheme.textSecondary)
        .padding(.horizontal, 7)
        .frame(height: 24)
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.11), in: Capsule())
    }
}

private struct SimulationAssetControls: View {
    let kind: StrategyExecutionKind
    @Binding var initialCapital: Double
    @Binding var allocationPercent: Double
    @Binding var feePercent: Double
    @Binding var period: SimulationPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("模拟资产")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(KairosTheme.textPrimary)

            Text("回测区间")
                .font(.system(size: 11))
                .foregroundStyle(KairosTheme.textSecondary)

            Picker("回测区间", selection: $period) {
                ForEach(SimulationPeriod.allCases) { item in
                    Text(LocalizedStringKey(item.rawValue))
                        .tag(item)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .controlSize(.small)

            HStack(spacing: 8) {
                Text("初始资金")
                    .font(.system(size: 11))
                    .foregroundStyle(KairosTheme.textSecondary)
                Spacer()
                Text("USDT")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textTertiary)
            }

            TextField(
                "100000",
                value: $initialCapital,
                format: .number.precision(.fractionLength(0))
            )
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 13, design: .rounded))
            .monospacedDigit()

            HStack(spacing: 6) {
                ForEach([10_000.0, 100_000.0, 1_000_000.0], id: \.self) { preset in
                    Button(presetLabel(preset)) {
                        initialCapital = preset
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(initialCapital == preset ? KairosTheme.accent : nil)
                }
            }

            if kind == .native {
                HStack {
                    Text("每次投入")
                    Spacer()
                    Text("\(Int(allocationPercent))%")
                        .monospacedDigit()
                }
                .font(.system(size: 11))
                .foregroundStyle(KairosTheme.textSecondary)

                Slider(value: $allocationPercent, in: 5...100, step: 5)
                    .tint(KairosTheme.accent)

                HStack {
                    Text("手续费率")
                        .font(.system(size: 11))
                        .foregroundStyle(KairosTheme.textSecondary)
                    Spacer()
                    TextField(
                        "0.10",
                        value: $feePercent,
                        format: .number.precision(.fractionLength(2))
                    )
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 72)
                    .font(.system(size: 11, design: .rounded))
                    .multilineTextAlignment(.trailing)
                    Text("%")
                        .font(.system(size: 11))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
            } else {
                Text("资金会替换脚本中的账户规模；Kraken OHLC 脚本会同步回测区间。其余仓位、手续费与信号规则由源码定义。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(KairosTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func presetLabel(_ value: Double) -> String {
        switch value {
        case 10_000: "$10K"
        case 100_000: "$100K"
        default: "$1M"
        }
    }
}

private struct NativeSimulationResultView: View {
    let result: NativeSimulationResult

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("回测结果 · \(result.strategyName)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text(
                        "\(result.symbol) · \(result.period.rawValue) · \(result.interval) · \(result.barCount) 根 Binance K 线 · 初始 \(lumenUSD(result.initialCapital, fractionDigits: 0))"
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
                Text(result.isHolding ? "模拟结束 · 仍持仓" : "模拟结束 · 已空仓")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }

            HStack(spacing: 0) {
                ResultMetric(
                    title: "期末权益",
                    value: lumenUSD(result.finalEquity),
                    tone: nil
                )
                ResultMetric(
                    title: "累计收益",
                    value: String(format: "%+.2f%%", result.totalReturnPercent),
                    tone: result.totalReturnPercent >= 0 ? .positive : .negative
                )
                ResultMetric(
                    title: "最大回撤",
                    value: String(format: "-%.2f%%", result.maxDrawdownPercent),
                    tone: result.maxDrawdownPercent > 0 ? .negative : nil
                )
                ResultMetric(
                    title: "胜率",
                    value: result.winRatePercent.map { String(format: "%.1f%%", $0) } ?? "—",
                    tone: nil
                )
                ResultMetric(
                    title: "已平仓交易",
                    value: "\(result.tradeCount) 笔",
                    tone: nil
                )
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("资产曲线")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                    Sparkline(
                        values: result.equityCurve,
                        color: result.totalReturnPercent >= 0 ? KairosTheme.mint : KairosTheme.coral,
                        lineWidth: 2
                    )
                    .frame(height: 72)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(
                        Color(nsColor: .quaternaryLabelColor).opacity(0.06),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                }
                .frame(maxWidth: .infinity)

                if !result.trades.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("最近成交")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(KairosTheme.textSecondary)
                        ForEach(Array(result.trades.suffix(4).reversed())) { trade in
                            HStack(spacing: 8) {
                                Text(trade.side)
                                    .font(.system(size: 10.5, weight: .semibold))
                                    .foregroundStyle(trade.side == "买入" ? KairosTheme.accent : KairosTheme.amber)
                                    .frame(width: 30, alignment: .leading)
                                Text(lumenUSD(trade.price))
                                    .font(.system(size: 10.5, weight: .medium))
                                    .monospacedDigit()
                                Spacer()
                                if let pnl = trade.realizedPnL {
                                    Text(String(format: "%@$%.2f", pnl >= 0 ? "+" : "-", abs(pnl)))
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(pnl >= 0 ? KairosTheme.mint : KairosTheme.coral)
                                        .monospacedDigit()
                                } else {
                                    Text(lumenUSD(trade.value, fractionDigits: 0))
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(KairosTheme.textSecondary)
                                        .monospacedDigit()
                                }
                            }
                        }
                    }
                    .frame(width: 292)
                } else {
                    Text("当前 K 线范围内没有触发完整交易。")
                        .font(.system(size: 11.5))
                        .foregroundStyle(KairosTheme.textSecondary)
                        .frame(width: 292, alignment: .leading)
                }
            }
        }
    }
}

private enum ResultTone {
    case positive
    case negative
}

private struct ResultMetric: View {
    let title: String
    let value: String
    let tone: ResultTone?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10.5))
                .foregroundStyle(KairosTheme.textTertiary)
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var color: Color {
        switch tone {
        case .positive: KairosTheme.mint
        case .negative: KairosTheme.coral
        case nil: KairosTheme.textPrimary
        }
    }
}

private struct PythonSimulationResultView: View {
    let result: PythonScriptSimulationResult

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("模拟结果 · \(result.strategyName)")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text(
                        "读取到 \(result.strategies.count) 个子策略 · \(result.period.rawValue) · 初始资产 \(lumenUSD(result.capitalUsed, fractionDigits: 0)) · 用时 \(String(format: "%.2f", result.duration)) 秒"
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
                Label("本地 Python 运行完成", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 228), spacing: 12)],
                spacing: 12
            ) {
                ForEach(Array(result.strategies.enumerated()), id: \.element.id) { index, strategy in
                    ScriptStrategyCard(index: index + 1, result: strategy)
                }
            }

            HStack(spacing: 14) {
                if let benchmark = result.benchmarkReturnPercent {
                    Label(
                        "同期买入持有 \(String(format: "%+.2f%%", benchmark))",
                        systemImage: "chart.line.downtrend.xyaxis"
                    )
                    .foregroundStyle(benchmark >= 0 ? KairosTheme.mint : KairosTheme.coral)
                }
                if let price = result.benchmarkPrice {
                    Text("最新价 \(lumenUSD(price, fractionDigits: 0))")
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
                if !result.periodApplied {
                    Text("该脚本未声明可调整的 Kraken 区间")
                        .foregroundStyle(KairosTheme.textTertiary)
                }
                Text("行情与结果由脚本自身的回测逻辑产生")
                    .foregroundStyle(KairosTheme.textTertiary)
            }
            .font(.system(size: 11, weight: .medium))

            DisclosureGroup("查看脚本原始输出") {
                Text(result.rawOutput.trimmingCharacters(in: .whitespacesAndNewlines))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        Color(nsColor: .quaternaryLabelColor).opacity(0.07),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .padding(.top, 6)
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundStyle(KairosTheme.textSecondary)
        }
    }
}

private struct ScriptStrategyCard: View {
    let index: Int
    let result: ScriptStrategyResult

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 8) {
                Text(String(format: "%02d", index))
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(KairosTheme.textTertiary)
                Text(result.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                    .lineLimit(2)
                Spacer(minLength: 4)
                if let position = result.positionNote {
                    Text(position)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.12), in: Capsule())
                }
            }

            Text(String(format: "%+.2f%%", result.returnPercent))
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(result.returnPercent >= 0 ? KairosTheme.mint : KairosTheme.coral)
                .monospacedDigit()

            HStack(spacing: 12) {
                if let finalEquity = result.finalEquity {
                    Text("期末 \(lumenUSD(finalEquity, fractionDigits: 0))")
                }
                if let trades = result.trades {
                    Text("交易 \(trades) 笔")
                }
            }
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(KairosTheme.textSecondary)

            if let wins = result.wins, let losses = result.losses {
                Text("胜 \(wins) · 负 \(losses)")
                    .font(.system(size: 10.5))
                    .foregroundStyle(KairosTheme.textTertiary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color(nsColor: .quaternaryLabelColor).opacity(0.065),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(KairosTheme.hairline, lineWidth: 0.75)
        }
    }
}
