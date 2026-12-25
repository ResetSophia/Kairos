import AppKit
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("通用", systemImage: "gearshape")
                }

            DeveloperSettingsView()
                .tabItem {
                    Label("开发者", systemImage: "hammer")
                }
        }
        .frame(width: 590, height: 430)
    }
}

private struct GeneralSettingsView: View {
    @EnvironmentObject private var preferences: AppPreferences
    @AppStorage("simulation.initialCapital") private var initialCapital = 100_000.0

    var body: some View {
        Form {
            Section("外观") {
                Picker("主题", selection: $preferences.appearance) {
                    ForEach(AppAppearance.allCases) { appearance in
                        Text(appearance.title)
                            .tag(appearance)
                    }
                }
                .pickerStyle(.segmented)

                Toggle("减少动态效果", isOn: $preferences.reduceMotion)
                Text("关闭页面切换、曲线绘制和交互反馈中的非必要动画。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("语言") {
                Picker("界面语言", selection: $preferences.language) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(language.displayName)
                            .tag(language)
                    }
                }
                .pickerStyle(.segmented)

                Text("语言切换会立即应用，不需要重新启动应用。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("策略模拟") {
                HStack {
                    Text("默认模拟资金")
                    Spacer()
                    TextField(
                        "100000",
                        value: $initialCapital,
                        format: .number.precision(.fractionLength(0))
                    )
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 130)
                    .multilineTextAlignment(.trailing)
                    Text("USDT")
                        .foregroundStyle(.secondary)
                }

                Toggle(
                    "运行本地 Python 前显示安全确认",
                    isOn: $preferences.confirmBeforePythonRun
                )
                Text("本地研究脚本拥有普通 Python 进程权限，并可访问网络。关闭确认后将直接运行你导入的代码。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

private struct DeveloperSettingsView: View {
    @State private var profile: GitHubProfile?
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            if isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在从 GitHub 读取开发者资料…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let profile {
                developer(profile)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(.secondary)
                    Text(errorMessage ?? "暂时无法读取 GitHub 资料")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Button("重试") {
                        Task { await loadProfile() }
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            await loadProfile()
        }
    }

    private func developer(_ profile: GitHubProfile) -> some View {
        VStack(spacing: 18) {
            Spacer(minLength: 10)

            AsyncImage(url: profile.avatarURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .scaledToFill()
                case .failure:
                    Image(systemName: "person.crop.circle.fill")
                        .resizable()
                        .foregroundStyle(.secondary)
                default:
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .frame(width: 88, height: 88)
            .clipShape(Circle())
            .overlay {
                Circle()
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.12), radius: 12, y: 5)

            VStack(spacing: 4) {
                Text(profile.resolvedName)
                    .font(.system(size: 22, weight: .semibold))
                Text("@\(profile.login)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                if let bio = profile.bio, !bio.isEmpty {
                    Text(bio)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
            }

            HStack(spacing: 10) {
                Label("资料来源：GitHub 公共 API", systemImage: "checkmark.seal")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)

                Button {
                    NSWorkspace.shared.open(profile.htmlURL)
                } label: {
                    Label("在 GitHub 打开", systemImage: "arrow.up.right.square")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }

            Divider()
                .frame(width: 360)

            VStack(spacing: 5) {
                Text("Kairos")
                    .font(.system(size: 13, weight: .semibold))
                Text("桌面行情与策略模拟 · SwiftUI")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 10)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @MainActor
    private func loadProfile() async {
        isLoading = true
        errorMessage = nil
        do {
            var request = URLRequest(url: URL(string: "https://api.github.com/users/ShiroNotsuu")!)
            request.timeoutInterval = 12
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("Kairos", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw URLError(.badServerResponse)
            }
            profile = try JSONDecoder().decode(GitHubProfile.self, from: data)
            isLoading = false
        } catch {
            profile = nil
            errorMessage = "GitHub 资料读取失败：\(error.localizedDescription)"
            isLoading = false
        }
    }
}

private struct GitHubProfile: Decodable {
    let login: String
    let name: String?
    let avatarURL: URL
    let bio: String?
    let htmlURL: URL

    var resolvedName: String {
        guard let name, !name.isEmpty else { return login }
        return name
    }

    enum CodingKeys: String, CodingKey {
        case login
        case name
        case avatarURL = "avatar_url"
        case bio
        case htmlURL = "html_url"
    }
}
