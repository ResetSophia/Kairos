import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct AccountHoverButton: View {
    @EnvironmentObject private var preferences: AppPreferences
    @State private var showPopover = false
    @State private var hideTask: DispatchWorkItem?

    var body: some View {
        Button {
            showPopover.toggle()
        } label: {
            ProfileAvatarView(
                image: preferences.avatarImage,
                monogram: preferences.monogram,
                size: 36
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("账户")
        .onHover { hovering in
            if hovering {
                openPopover()
            } else {
                scheduleClose()
            }
        }
        .popover(isPresented: $showPopover, arrowEdge: .bottom) {
            AccountPopoverContent(
                onHoverChanged: { hovering in
                    hovering ? openPopover() : scheduleClose()
                }
            )
            .environmentObject(preferences)
        }
    }

    private func openPopover() {
        hideTask?.cancel()
        hideTask = nil
        if !showPopover {
            showPopover = true
        }
    }

    private func scheduleClose() {
        hideTask?.cancel()
        let task = DispatchWorkItem {
            showPopover = false
        }
        hideTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: task)
    }
}

struct ProfileAvatarView: View {
    let image: NSImage?
    let monogram: String
    let size: CGFloat

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Circle()
                        .fill(KairosTheme.accent.gradient)
                    Text(monogram)
                        .font(.system(size: size * 0.38, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay {
            Circle()
                .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct AccountPopoverContent: View {
    let onHoverChanged: (Bool) -> Void

    @EnvironmentObject private var preferences: AppPreferences
    @Environment(\.openSettings) private var openSettings
    @State private var draftUsername = ""
    @State private var savedNotice = false

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 13) {
                ProfileAvatarView(
                    image: preferences.avatarImage,
                    monogram: preferences.monogram,
                    size: 64
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(preferences.displayName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(KairosTheme.textPrimary)
                    Text("本地账户 · 仅保存在这台 Mac")
                        .font(.system(size: 10.5))
                        .foregroundStyle(KairosTheme.textSecondary)
                }
                Spacer()
            }

            Divider()

            VStack(alignment: .leading, spacing: 7) {
                Text("用户名")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)

                HStack(spacing: 8) {
                    TextField("用户名", text: $draftUsername)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(saveUsername)
                    Button("保存", action: saveUsername)
                        .buttonStyle(.borderedProminent)
                        .tint(KairosTheme.accent)
                        .disabled(
                            draftUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || draftUsername == preferences.username
                        )
                }

                if savedNotice {
                    Text("用户名已保存")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(KairosTheme.mint)
                        .transition(.opacity)
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("头像")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(KairosTheme.textSecondary)

                HStack(spacing: 8) {
                    Button {
                        chooseAvatar()
                    } label: {
                        Label("选择图片…", systemImage: "photo")
                    }
                    .buttonStyle(.bordered)

                    if preferences.avatarImage != nil {
                        Button("移除头像", role: .destructive) {
                            preferences.removeAvatar()
                        }
                        .buttonStyle(.bordered)
                    }

                    Spacer()
                }

                Text("图片会居中裁成方形，并保存在应用支持目录。")
                    .font(.system(size: 10))
                    .foregroundStyle(KairosTheme.textTertiary)

                if let error = preferences.avatarError {
                    Text(error)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(KairosTheme.coral)
                }
            }

            Divider()

            HStack {
                Button {
                    openSettings()
                } label: {
                    Label("软件设置…", systemImage: "gearshape")
                }
                .buttonStyle(.plain)
                .foregroundStyle(KairosTheme.textSecondary)

                Spacer()

                Text("⌘ ,")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(KairosTheme.textTertiary)
            }
        }
        .padding(18)
        .frame(width: 312)
        .onAppear {
            draftUsername = preferences.username
        }
        .onHover(perform: onHoverChanged)
    }

    private func saveUsername() {
        preferences.saveUsername(draftUsername)
        draftUsername = preferences.username
        withAnimation(.easeOut(duration: 0.16)) {
            savedNotice = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            withAnimation(.easeOut(duration: 0.16)) {
                savedNotice = false
            }
        }
    }

    private func chooseAvatar() {
        let panel = NSOpenPanel()
        panel.title = "选择账户头像"
        panel.prompt = "使用此图片"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url {
            preferences.setAvatar(from: url)
        }
    }
}
