import SwiftUI

@main
struct WeChatKeyboardTunerApp: App {
    @StateObject private var store = TunerStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

/// 全局状态：配置、插件路径、提示信息
final class TunerStore: ObservableObject {
    @Published var config = KeyboardConfig.load()
    @Published var pluginDir: URL? = RootFileManager.locatePluginDirectory()
    @Published var status: String = ""
    @Published var isRoot: Bool = RootFileManager.isRoot
    @Published var backupReady: Bool = false

    init() {
        refresh()
    }

    func refresh() {
        pluginDir = RootFileManager.locatePluginDirectory()
        isRoot = RootFileManager.isRoot
        if let dir = pluginDir {
            try? RootFileManager.ensureBackup(pluginDir: dir)
            backupReady = FileManager.default.fileExists(
                atPath: RootFileManager.backupRoot.appendingPathComponent(".backup_done").path
            )
            status = "已定位 wxkb_plugin.appex（\(RootFileManager.iniFiles(in: dir).count) 个 ini，\(RootFileManager.imageAssets(in: dir).count) 个图片资源）"
        } else {
            status = "未找到微信输入法插件目录，请确认已安装微信输入法且 App 以 root 运行"
        }
    }

    /// 读取当前 ini 中已有的 UPINPUT 短语，便于在现有基础上增删
    func loadPhrasesFromINI() {
        guard let dir = pluginDir else { status = "插件目录不可用"; return }
        let found = INIStore.readPhrases(in: dir)
        config.phrases = found
        config.save()
        status = "已从 ini 读取 \(found.count) 条现有 UPINPUT 短语"
    }

    func apply() {
        guard let dir = pluginDir else { status = "插件目录不可用"; return }
        do {
            try RootFileManager.ensureBackup(pluginDir: dir)
            try INIStore.apply(config: config, to: dir)
            if let icon = config.customIconTarget, let staged = config.pendingIconFile {
                try RootFileManager.applyAsset(stagedFileName: staged,
                                               targetRelativePath: icon.relativePath,
                                               pluginDir: dir)
            }
            if let bg = config.customBackgroundTarget, let staged = config.pendingBackgroundFile {
                try RootFileManager.applyAsset(stagedFileName: staged,
                                               targetRelativePath: bg.relativePath,
                                               pluginDir: dir)
            }
            // 所有 ini 与图片都写完后统一重签，避免覆盖图片后签名失效导致资源不加载
            let signed = RootFileManager.reSignPluginIfNeeded(pluginDir: dir)
            config.save()
            RootFileManager.restartKeyboard()
            let bg = RootFileManager.currentNormalKeyBG(in: dir) ?? "未读取到"
            let iconHint = config.customIconTarget?.relativePath ?? "未选"
            status = "已应用并重启键盘 · BG=\(bg) · 图标目标=\(iconHint) · 伪签\(signed ? "完成" : "跳过")"
        } catch {
            status = "应用失败：\(error.localizedDescription)"
        }
    }

    /// 手动强制结束全部 wxkb 相关进程（含键盘扩展）
    func forceRestartKeyboard() {
        RootFileManager.restartKeyboard()
        status = "已结束 wxkb 相关进程；请完全关闭当前输入 App 后重新打开键盘"
    }

    func restore() {
        guard let dir = pluginDir else { status = "插件目录不可用"; return }
        do {
            try RootFileManager.restoreFromBackup(pluginDir: dir)
            config = KeyboardConfig()
            config.save()
            RootFileManager.restartKeyboard()
            status = "已还原默认状态"
        } catch {
            status = "还原失败：\(error.localizedDescription)"
        }
    }
}
