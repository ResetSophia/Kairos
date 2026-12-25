import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct StrategiesView: View {
    @Binding var strategies: [StrategyFile]
    @Binding var selectedStrategyID: UUID?
    @Binding var importPulse: Bool
    let feedStatus: String
    let isLive: Bool
    let onSearch: () -> Void

    @State private var isDropTargeted = false
    @State private var importMessage: String?

    private var selectedStrategy: StrategyFile? {
        strategies.first(where: { $0.id == selectedStrategyID }) ?? strategies.first
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                TopHeader(
                    section: .strategies,
                    trailingHint: feedStatus,
                    isLive: isLive,
                    onSearch: onSearch
                )
                    .padding(.bottom, 3)

                HStack(alignment: .top, spacing: 18) {
                    StrategyCodeWorkbench(strategy: selectedStrategy)
                        .frame(maxWidth: .infinity)

                    VStack(spacing: 18) {
                        ImportDropZone(
                            isDropTargeted: isDropTargeted,
                            importPulse: importPulse,
                            importMessage: importMessage,
                            onChoose: presentOpenPanel
                        )
                        .dropDestination(for: URL.self) { urls, _ in
                            importFiles(urls)
                            return true
                        } isTargeted: { targeted in
                            withAnimation(.easeOut(duration: 0.18)) {
                                isDropTargeted = targeted
                            }
                        }

                        StrategyLibraryCard(
                            strategies: strategies,
                            selectedStrategyID: selectedStrategy?.id,
                            onSelect: { strategy in
                                withAnimation(.easeInOut(duration: 0.22)) {
                                    selectedStrategyID = strategy.id
                                }
                            },
                            onImport: presentOpenPanel
                        )
                    }
                    .frame(width: 354)
                }

                StrategySimulationPanel(strategy: selectedStrategy)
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
        }
    }

    private func presentOpenPanel() {
        let panel = NSOpenPanel()
        panel.title = "选择 Python 策略文件"
        panel.message = "选择 .py 文件，在 Lumen 中预览源码。文件保留在原位置，不会被执行。"
        panel.prompt = "导入预览"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        if let pythonType = UTType(filenameExtension: "py") {
            panel.allowedContentTypes = [pythonType]
        } else {
            panel.allowedContentTypes = [.plainText]
        }

        if panel.runModal() == .OK {
            importFiles(panel.urls)
        }
    }

    private func importFiles(_ urls: [URL]) {
        let pythonURLs = urls.filter { $0.pathExtension.lowercased() == "py" }
        guard !pythonURLs.isEmpty else {
            withAnimation(.easeOut(duration: 0.2)) {
                importMessage = "这里只接收 .py 策略文件"
            }
            return
        }

        var imported: [StrategyFile] = []
        for url in pythonURLs {
            guard let data = try? Data(contentsOf: url) else {
                continue
            }
            let previewData = data.prefix(28_000)
            let code = String(decoding: previewData, as: UTF8.self)
            let rawName = url.deletingPathExtension().lastPathComponent
            let prettyName = rawName
                .replacingOccurrences(of: "_", with: " ")
                .replacingOccurrences(of: "-", with: " ")
                .split(separator: " ")
                .map { $0.prefix(1).uppercased() + $0.dropFirst() }
                .joined(separator: " ")
            let displayName = prettyName.isEmpty ? url.lastPathComponent : prettyName

            imported.append(
                StrategyFile(
                    name: displayName,
                    filename: url.lastPathComponent,
                    code: code.isEmpty ? "# 文件为空，暂无可预览的源码。" : code,
                    status: data.count > previewData.count ? "已导入 · 仅展示前 28 KB" : "已导入 · 仅预览",
                    isSample: false,
                    importedAt: Date()
                )
            )
        }

        guard !imported.isEmpty else {
            withAnimation(.easeOut(duration: 0.2)) {
                importMessage = "没有读到可预览的 UTF-8 Python 源码"
            }
            return
        }

        withAnimation(.spring(response: 0.44, dampingFraction: 0.84)) {
            strategies.insert(contentsOf: imported, at: 0)
            selectedStrategyID = imported.first?.id
            importMessage = "已导入并保存 \(imported.count) 个文件 · 不会自动运行"
            importPulse = true
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            withAnimation(.easeOut(duration: 0.25)) {
                importPulse = false
            }
        }
    }
}

private struct StrategyCodeWorkbench: View {
    let strategy: StrategyFile?

    var body: some View {
        VStack(spacing: 0) {
            editorHeader

            if let strategy {
                CodeEditorView(code: strategy.code)
                    .frame(height: 372)
                    .padding(.horizontal, 15)
                    .padding(.top, 14)

                editorFooter(strategy)
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 17)
            } else {
                emptyEditor
            }
        }
        .frame(maxWidth: .infinity, minHeight: 521, alignment: .top)
        .lumenPanel(radius: 24, raised: true)
    }

    private var editorHeader: some View {
        HStack(spacing: 9) {
            HStack(spacing: 6) {
                Circle().fill(KairosTheme.coral.opacity(0.9)).frame(width: 8, height: 8)
                Circle().fill(KairosTheme.amber.opacity(0.9)).frame(width: 8, height: 8)
                Circle().fill(KairosTheme.mint.opacity(0.9)).frame(width: 8, height: 8)
            }

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1, height: 18)
                .padding(.horizontal, 3)

            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(KairosTheme.accent.opacity(0.12))
                Image(systemName: "chevron.left.forwardslash.chevron.right")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(KairosTheme.accent)
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(strategy?.filename ?? "未选择策略")
                    .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(KairosTheme.textPrimary)
                Text(strategy?.name ?? "从右侧导入 .py 文件")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textTertiary)
            }

            Spacer()

            GlassTag(text: "PYTHON 3", icon: "chevron.left.forwardslash.chevron.right", color: KairosTheme.cyan)
            GlassTag(text: "只读预览", icon: "eye.fill", color: KairosTheme.textSecondary)
        }
        .padding(.horizontal, 19)
        .padding(.top, 16)
    }

    private func editorFooter(_ strategy: StrategyFile) -> some View {
        HStack(spacing: 13) {
            EditorMetric(icon: "text.alignleft", label: "\(strategy.lineCount) 行")
            EditorMetric(icon: "internaldrive.fill", label: fileSize(strategy.code))
            EditorMetric(icon: "clock.fill", label: strategy.isSample ? "内置示例" : "刚刚导入")

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(KairosTheme.textSecondary)
                Text("只读取并高亮源码，不加载、不执行")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)
            }
        }
    }

    private var emptyEditor: some View {
        VStack(spacing: 13) {
            Image(systemName: "doc.badge.plus")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(KairosTheme.textTertiary)
            Text("还没有可预览的策略")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(KairosTheme.textPrimary)
            Text("从右侧选择一个示例，或导入你的 .py 文件。")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 390)
    }

    private func fileSize(_ code: String) -> String {
        let bytes = code.utf8.count
        if bytes >= 1_024 {
            return String(format: "%.1f KB", Double(bytes) / 1_024)
        }
        return "\(bytes) B"
    }
}

private struct EditorMetric: View {
    let icon: String
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(KairosTheme.textTertiary)
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .foregroundStyle(KairosTheme.textSecondary)
        }
    }
}

private struct CodeEditorView: View {
    let code: String

    private var lines: [String] {
        code.components(separatedBy: .newlines)
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                    HStack(alignment: .top, spacing: 0) {
                        Text(String(format: "%02d", index + 1))
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color(hex: 0x6F7682))
                            .frame(width: 34, alignment: .trailing)
                            .padding(.top, 1)

                        Rectangle()
                            .fill(Color.white.opacity(0.065))
                            .frame(width: 1)
                            .padding(.horizontal, 12)
                            .padding(.vertical, -1)

                        Text(SyntaxHighlighter.shared.highlight(line))
                            .font(.system(size: 12, weight: .regular, design: .monospaced))
                            .lineSpacing(3.5)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(minHeight: 21, alignment: .top)
                    .padding(.vertical, 1.5)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 14)
        }
        .scrollIndicators(.visible)
        .background(Color(hex: 0x111318), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private final class SyntaxHighlighter {
    static let shared = SyntaxHighlighter()

    private let regex: NSRegularExpression
    private let keywords: Set<String> = [
        "from", "import", "class", "def", "if", "elif", "else", "and", "or", "not", "in", "is",
        "return", "for", "while", "True", "False", "None", "with", "as", "pass", "break", "continue"
    ]

    private init() {
        let pattern = #"(\s+|#.*$|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\b\d+(?:\.\d+)?\b|\b[A-Za-z_][A-Za-z0-9_]*\b|\S)"#
        regex = try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
    }

    func highlight(_ line: String) -> AttributedString {
        let nsLine = line as NSString
        let fullRange = NSRange(location: 0, length: nsLine.length)
        let matches = regex.matches(in: line, options: [], range: fullRange)
        var result = AttributedString()

        for match in matches {
            let token = nsLine.substring(with: match.range)
            var run = AttributedString(token)
            run.foregroundColor = color(for: token, range: match.range, in: nsLine)
            result.append(run)
        }
        return result
    }

    private func color(for token: String, range: NSRange, in line: NSString) -> Color {
        if token.trimmingCharacters(in: .whitespaces).isEmpty {
            return Color(hex: 0xD5D9E0)
        }
        if token.hasPrefix("#") {
            return Color(hex: 0x7F8A99)
        }
        if token.hasPrefix("\"") || token.hasPrefix("'") {
            return Color(hex: 0xD8A96E)
        }
        if keywords.contains(token) {
            return Color(hex: 0xC792EA)
        }
        if token == "self" {
            return Color(hex: 0xF38BA8)
        }
        if token.first?.isNumber == true {
            return Color(hex: 0xE5C07B)
        }

        let end = range.location + range.length
        if end < line.length {
            let suffix = line.substring(from: end)
            let trimmed = suffix.drop(while: { $0 == " " || $0 == "\t" })
            if trimmed.first == "(" {
                return Color(hex: 0x61AFEF)
            }
        }
        if token.first?.isUppercase == true {
            return Color(hex: 0x7DD3FC)
        }
        return Color(hex: 0xD5D9E0)
    }
}

private struct ImportDropZone: View {
    let isDropTargeted: Bool
    let importPulse: Bool
    let importMessage: String?
    let onChoose: () -> Void

    private var isActive: Bool {
        isDropTargeted || importPulse
    }

    var body: some View {
        Button(action: onChoose) {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(KairosTheme.accent.opacity(isActive ? 0.18 : 0.10))
                    Image(systemName: isActive ? "checkmark" : "arrow.up.doc")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(KairosTheme.accent)
                }
                .frame(width: 44, height: 44)

                VStack(spacing: 3) {
                    Text(isDropTargeted ? "松手即可导入" : "导入 .py 策略")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text("拖入文件，或点击选择本地文件")
                        .font(.system(size: 11))
                        .foregroundStyle(KairosTheme.textSecondary)
                }

                HStack(spacing: 5) {
                    Image(systemName: "lock")
                        .font(.system(size: 9, weight: .semibold))
                    Text(".py · 只读预览 · 不执行")
                        .font(.system(size: 10, weight: .medium))
                }
                .foregroundStyle(KairosTheme.textTertiary)
            }
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
            .frame(height: 190)
            .functionalGlass(
                in: RoundedRectangle(cornerRadius: 20, style: .continuous),
                interactive: true
            )
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        isActive
                        ? KairosTheme.accent
                        : Color(nsColor: .secondaryLabelColor).opacity(0.34),
                        style: StrokeStyle(lineWidth: isActive ? 1.5 : 1, dash: isActive ? [] : [6, 5])
                    )
            }
            .overlay(alignment: .bottom) {
                if let importMessage {
                    Text(importMessage)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(KairosTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
                        .overlay { Capsule().strokeBorder(KairosTheme.hairline, lineWidth: 1) }
                        .offset(y: 9)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .buttonStyle(.plain)
    }
}

private struct StrategyLibraryCard: View {
    let strategies: [StrategyFile]
    let selectedStrategyID: UUID?
    let onSelect: (StrategyFile) -> Void
    let onImport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                PaneTitle("策略列表", eyebrow: "STRATEGY LIBRARY")
                Spacer()
                Button(action: onImport) {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 9, weight: .bold))
                        Text("导入")
                            .font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundStyle(KairosTheme.accent)
                    .padding(.horizontal, 10)
                    .frame(height: 29)
                    .background(KairosTheme.accent.opacity(0.10), in: Capsule())
                }
                .buttonStyle(PressLiftButtonStyle(hoverScale: 1.0))
            }

            DividerGlow()

            ScrollView {
                LazyVStack(spacing: 7) {
                    ForEach(strategies) { strategy in
                        StrategyListRow(
                            strategy: strategy,
                            isSelected: strategy.id == selectedStrategyID
                        ) {
                            onSelect(strategy)
                        }
                    }
                }
                .padding(.vertical, 1)
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 220)

            if strategies.isEmpty {
                emptyLibrary
            }

            HStack(spacing: 6) {
                Circle()
                    .fill(KairosTheme.textTertiary)
                    .frame(width: 5, height: 5)
                Text("导入的策略保存在本机，可跨启动继续预览。")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(KairosTheme.textTertiary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lumenPanel(radius: 24)
    }

    private var emptyLibrary: some View {
        VStack(spacing: 8) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(KairosTheme.textTertiary)
            Text("还没有策略")
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(KairosTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
    }
}

private struct StrategyListRow: View {
    let strategy: StrategyFile
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            isSelected
                            ? KairosTheme.accent.opacity(0.15)
                            : Color(nsColor: .quaternaryLabelColor).opacity(0.10)
                        )
                    Image(systemName: strategy.isSample ? "doc.text.fill" : "doc.badge.gearshape.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? KairosTheme.accent : KairosTheme.textSecondary)
                }
                .frame(width: 35, height: 35)

                VStack(alignment: .leading, spacing: 2) {
                    Text(strategy.name)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                        .lineLimit(1)
                    Text(strategy.filename)
                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(KairosTheme.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                VStack(alignment: .trailing, spacing: 3) {
                    Circle()
                        .fill(strategy.isSample ? KairosTheme.amber : KairosTheme.accent)
                        .frame(width: 5, height: 5)
                    Text(strategy.isSample ? "示例" : "已导入")
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(strategy.isSample ? KairosTheme.amber : KairosTheme.accent)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 52)
            .background {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        isSelected
                        ? KairosTheme.accent.opacity(0.09)
                        : Color(nsColor: .quaternaryLabelColor).opacity(isHovering ? 0.08 : 0.035)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                isSelected ? KairosTheme.accent.opacity(0.16) : KairosTheme.hairline,
                                lineWidth: 1
                            )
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

private struct StrategyBoundaryRibbon: View {
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "info.circle")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("当前原型范围")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                Text("可以导入或拖入 .py 文件并阅读源码，导入内容保存在本机；策略执行、回测和交易下单尚未接入。")
                    .font(.system(size: 11.5))
                    .foregroundStyle(KairosTheme.textSecondary)
            }

            Spacer()

            Label("源码预览可用", systemImage: "checkmark.circle.fill")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lumenPanel(radius: 18)
    }
}
