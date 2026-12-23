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

/// 资源替换目标（左上角图标 / 键盘背景）
struct ImageTarget: Codable, Equatable {
    /// 相对 wxkb_plugin.appex 的路径，例如 "icon_plus_logo@3x.png" 或 "Background_Files/xxx.png"
    var relativePath: String
    var kind: String   // "icon" | "background"
}

/// 用户当前生效的配置
struct KeyboardConfig: Codable {
    var phrases: [LongPressPhrase] = []
    var presetID: String = ThemePreset.presets[0].id
    var lightPalette: KeyboardPalette = ThemePreset.presets[0].light
    var darkPalette: KeyboardPalette = ThemePreset.presets[0].dark
    var customIconTarget: ImageTarget? = nil
    var customBackgroundTarget: ImageTarget? = nil
    /// 暂存于 App Documents 的待应用图片文件名（点「应用修改」时才写入 appex）
    var pendingIconFile: String? = nil
    var pendingBackgroundFile: String? = nil
    /// 为 true 时一次性覆盖 appex 内全部疑似背景大图，避免单个目标选错导致背景不生效
    var backgroundBatchMode: Bool? = nil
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
              var config = try? JSONDecoder().decode(KeyboardConfig.self, from: data) else {
            return KeyboardConfig()
        }
        // v1.1.6 起移除图标修改，清理旧版本残留配置
        config.customIconTarget = nil
        config.pendingIconFile = nil
        return config
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            try? data.write(to: KeyboardConfig.storageURL)
        }
    }
}
