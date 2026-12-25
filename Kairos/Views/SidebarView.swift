import SwiftUI

struct SidebarView: View {
    @Binding var selection: AppSection
    @Binding var overviewSubsection: OverviewSubsection
    @Binding var isCollapsed: Bool
    let strategyCount: Int
    let feedStatus: String
    let transportDetail: String
    let isLive: Bool
    let onToggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            if !isCollapsed {
                Text("工作台")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(KairosTheme.textTertiary)
                    .padding(.top, 26)
                    .padding(.bottom, 10)
                    .padding(.horizontal, 12)
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            }

            VStack(spacing: 4) {
                ForEach(Array(AppSection.allCases.enumerated()), id: \.element.id) { index, item in
                    VStack(spacing: 2) {
                        SidebarRow(
                            item: item,
                            shortcut: "⌘\(index + 1)",
                            badge: item == .strategies ? "\(strategyCount)" : nil,
                            isSelected: selection == item,
                            isCollapsed: isCollapsed
                        ) {
                            if isCollapsed {
                                selection = item
                            } else {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    selection = item
                                }
                            }
                        }

                        if item == .overview, !isCollapsed {
                            VStack(spacing: 2) {
                                ForEach(OverviewSubsection.allCases) { subsection in
                                    SidebarSubRow(
                                        subsection: subsection,
                                        isSelected: selection == .overview && overviewSubsection == subsection
                                    ) {
                                        selection = .overview
                                        overviewSubsection = subsection
                                    }
                                }
                            }
                            .padding(.leading, 31)
                            .padding(.trailing, 4)
                            .padding(.bottom, 4)
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, isCollapsed ? 14 : 0)

            Spacer(minLength: 20)

            if isCollapsed {
                VStack(spacing: 10) {
                    Circle()
                        .fill(isLive ? KairosTheme.mint : KairosTheme.amber)
                        .frame(width: 7, height: 7)
                    Image(systemName: "info.circle")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(KairosTheme.textTertiary)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 17)
            } else {
                prototypeNote
                    .padding(.horizontal, 12)
                    .padding(.bottom, 14)

                Divider()
                    .overlay(KairosTheme.hairline)
                    .padding(.horizontal, 12)

                HStack(spacing: 7) {
                    Circle()
                        .fill(isLive ? KairosTheme.mint : KairosTheme.amber)
                        .frame(width: 6, height: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(feedStatus)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(KairosTheme.textSecondary)
                        Text("公共行情 · \(transportDetail)")
                            .font(.system(size: 9.5))
                            .foregroundStyle(KairosTheme.textTertiary)
                    }
                }
                .padding(.horizontal, 13)
                .padding(.top, 12)
                .padding(.bottom, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .functionalGlass(
            in: RoundedRectangle(cornerRadius: 26, style: .continuous),
            interactive: true
        )
    }

    @ViewBuilder
    private var header: some View {
        if isCollapsed {
            VStack(spacing: 10) {
                toggleButton
                BrandMark(size: 30)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 12)
        } else {
            HStack(spacing: 10) {
                BrandMark(size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Kairos")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text("Market Studio")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                .transition(.opacity.combined(with: .move(edge: .leading)))
                Spacer(minLength: 4)
                toggleButton
            }
            .padding(.horizontal, 12)
            .padding(.top, 16)
        }
    }

    private var toggleButton: some View {
        Button(action: onToggle) {
            Image(systemName: "sidebar.left")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(KairosTheme.textSecondary)
                .rotationEffect(.degrees(isCollapsed ? 180 : 0))
                .frame(width: 28, height: 28)
                .background(
                    Color(nsColor: .quaternaryLabelColor).opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(isCollapsed ? "展开侧边栏" : "收起侧边栏")
        .accessibilityLabel(isCollapsed ? "展开侧边栏" : "收起侧边栏")
    }

    private var prototypeNote: some View {
        HStack(alignment: .top, spacing: 9) {
            Image(systemName: "info.circle")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(KairosTheme.textSecondary)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 3) {
                Text("数据说明")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(KairosTheme.textPrimary)
                Text("行情只读；策略在本机读取、模拟，不会真实下单。")
                    .font(.system(size: 10.5))
                    .foregroundStyle(KairosTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct SidebarRow: View {
    let item: AppSection
    let shortcut: String
    let badge: String?
    let isSelected: Bool
    let isCollapsed: Bool
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: isCollapsed ? 0 : 10) {
                Image(systemName: item.icon)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(isSelected ? KairosTheme.accent : KairosTheme.textSecondary)
                    .frame(width: 22)

                if !isCollapsed {
                    Group {
                        Text(item.title)
                            .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(KairosTheme.textPrimary)

                        Spacer()

                        if let badge {
                            Text(badge)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(KairosTheme.textSecondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.16), in: Capsule())
                        } else {
                            Text(shortcut)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(KairosTheme.textTertiary)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .leading)))
                }
            }
            .padding(.horizontal, isCollapsed ? 0 : 10)
            .frame(maxWidth: .infinity, alignment: isCollapsed ? .center : .leading)
            .frame(height: 38)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(rowBackground)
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

    private var rowBackground: Color {
        if isSelected {
            return KairosTheme.accent.opacity(0.16)
        }
        if isHovering {
            return Color(nsColor: .quaternaryLabelColor).opacity(0.10)
        }
        return Color.clear
    }
}

private struct SidebarSubRow: View {
    let subsection: OverviewSubsection
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: subsection.icon)
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(isSelected ? KairosTheme.accent : KairosTheme.textTertiary)
                    .frame(width: 16)
                Text(subsection.title)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? KairosTheme.textPrimary : KairosTheme.textSecondary)
                Spacer()
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isSelected
                        ? KairosTheme.accent.opacity(0.11)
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
