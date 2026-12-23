import Foundation

/// 一条长按 / 上滑快捷短语，基于真实 ini 的 [KEY_xxx] UPINPUT 字段
struct LongPressPhrase: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    /// 目标 ini 文件名（不含扩展名），例如 t9_number、t26_pinyin、t9_pinyin
    var target: String
    /// 触发键名（不带 KEY_ 前缀），例如 1、2、a、Q
    var key: String
    /// 上屏短语内容，写入 UPINPUT=
    var phrase: String

    var section: String { "KEY_" + key.uppercased() }
    var fileName: String { target.hasSuffix(".ini") ? target : target + ".ini" }
}

/// 用户当前生效的配置
struct KeyboardConfig: Codable {
    var phrases: [LongPressPhrase] = []
    var presetID: String = ThemePreset.presets[0].id
    var lightPalette: KeyboardPalette = ThemePreset.presets[0].light
    var darkPalette: KeyboardPalette = ThemePreset.presets[0].dark
    /// 深色键背景十六进制透明度（默认 66 ≈ 40%，与官方默认一致）
    var darkKeyAlpha: String = "66"
    var updatedAt: Date = Date()

    static let documentsDir = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]

    static let storageURL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("config.json")

    static func load() -> KeyboardConfig {
        guard let data = try? Data(contentsOf: storageURL),
              let config = try? JSONDecoder().decode(KeyboardConfig.self, from: data) else {
            return KeyboardConfig()
        }
        return config
    }

    /// 清理旧版图片模块在 App 沙盒内遗留的暂存图片，不占用系统空间
    static func cleanupLegacyFiles() {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: documentsDir.path) else { return }
        for name in names where name.hasPrefix("pending_bg.") || name.hasPrefix("pending_icon.") {
            try? fm.removeItem(at: documentsDir.appendingPathComponent(name))
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            try? data.write(to: KeyboardConfig.storageURL)
        }
    }
}
