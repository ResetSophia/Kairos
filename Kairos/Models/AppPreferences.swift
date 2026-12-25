import AppKit
import Combine
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case simplifiedChinese = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .simplifiedChinese: "简体中文"
        case .english: "English"
        }
    }

    var locale: Locale {
        Locale(identifier: rawValue)
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

@MainActor
final class AppPreferences: ObservableObject {
    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Keys.language)
        }
    }

    @Published var appearance: AppAppearance {
        didSet {
            UserDefaults.standard.set(appearance.rawValue, forKey: Keys.appearance)
        }
    }

    @Published var username: String {
        didSet {
            UserDefaults.standard.set(username, forKey: Keys.username)
        }
    }

    @Published var reduceMotion: Bool {
        didSet {
            UserDefaults.standard.set(reduceMotion, forKey: Keys.reduceMotion)
        }
    }

    @Published var confirmBeforePythonRun: Bool {
        didSet {
            UserDefaults.standard.set(confirmBeforePythonRun, forKey: Keys.confirmPython)
        }
    }

    @Published private(set) var avatarImage: NSImage?
    @Published var avatarError: String?

    private enum Keys {
        static let language = "app.language"
        static let appearance = "app.appearance"
        static let username = "app.username"
        static let reduceMotion = "app.reduceMotion"
        static let confirmPython = "simulation.confirmPython"
    }

    init() {
        let defaults = UserDefaults.standard
        Self.migrateLegacyDefaults(into: defaults)
        language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .simplifiedChinese
        appearance = AppAppearance(rawValue: defaults.string(forKey: Keys.appearance) ?? "") ?? .system
        let storedName = defaults.string(forKey: Keys.username) ?? "Shiro"
        username = storedName.isEmpty ? "Shiro" : storedName
        reduceMotion = defaults.object(forKey: Keys.reduceMotion) as? Bool ?? false
        confirmBeforePythonRun = defaults.object(forKey: Keys.confirmPython) as? Bool ?? true
        avatarImage = nil
        if let data = Self.loadAvatarData(), let image = NSImage(data: data) {
            avatarImage = image
        }
    }

    var displayName: String {
        let trimmed = username.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "User" : trimmed
    }

    var monogram: String {
        String(displayName.prefix(1)).uppercased()
    }

    func saveUsername(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        username = trimmed.isEmpty ? "User" : String(trimmed.prefix(40))
    }

    func setAvatar(from url: URL) {
        guard let data = AvatarImageProcessor.squarePNG(from: url) else {
            avatarError = "无法读取这张图片"
            return
        }
        do {
            try FileManager.default.createDirectory(
                at: Self.avatarURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try data.write(to: Self.avatarURL, options: .atomic)
            avatarImage = NSImage(data: data)
            avatarError = nil
        } catch {
            avatarError = "头像保存失败"
        }
    }

    func removeAvatar() {
        try? FileManager.default.removeItem(at: Self.avatarURL)
        avatarImage = nil
        avatarError = nil
    }

    private static var avatarURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Kairos/Profile", isDirectory: true)
            .appendingPathComponent("avatar.png")
    }

    private static var legacyAvatarURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("LumenMarkets/Profile", isDirectory: true)
            .appendingPathComponent("avatar.png")
    }

    private static func loadAvatarData() -> Data? {
        if let data = try? Data(contentsOf: avatarURL) {
            return data
        }
        guard let legacy = try? Data(contentsOf: legacyAvatarURL) else { return nil }
        try? FileManager.default.createDirectory(
            at: avatarURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? legacy.write(to: avatarURL, options: .atomic)
        return legacy
    }

    private static func migrateLegacyDefaults(into defaults: UserDefaults) {
        guard let legacy = defaults.persistentDomain(forName: "com.shironotsu.lumenmarkets") else {
            return
        }
        let keys = [
            Keys.language,
            Keys.appearance,
            Keys.username,
            Keys.reduceMotion,
            Keys.confirmPython,
            "simulation.initialCapital",
            "simulation.allocationPercent",
            "simulation.feePercent",
            "simulation.period"
        ]
        for key in keys where defaults.object(forKey: key) == nil {
            if let value = legacy[key] {
                defaults.set(value, forKey: key)
            }
        }
    }
}

enum AvatarImageProcessor {
    static func squarePNG(from url: URL, pixels: Int = 512) -> Data? {
        guard let image = NSImage(contentsOf: url), image.size.width > 0, image.size.height > 0 else {
            return nil
        }
        let side = min(image.size.width, image.size.height)
        let sourceRect = CGRect(
            x: (image.size.width - side) / 2,
            y: (image.size.height - side) / 2,
            width: side,
            height: side
        )
        guard let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pixels,
            pixelsHigh: pixels,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return nil
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        image.draw(
            in: NSRect(x: 0, y: 0, width: pixels, height: pixels),
            from: sourceRect,
            operation: .copy,
            fraction: 1
        )
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.representation(using: .png, properties: [:])
    }
}
