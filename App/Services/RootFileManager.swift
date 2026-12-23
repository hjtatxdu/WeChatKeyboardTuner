import Foundation
import Darwin
import UIKit

/// 微信输入法安装目录定位与 root 文件操作。
/// 仅适用于 Dopamine / rootless 越狱环境，App 由 deb 安装并具备 root 权限。
enum RootFileManager {

    /// 备份放在越狱文件系统，卸载 App 时不会被系统清除
    static let backupRoot = URL(fileURLWithPath: "/var/mobile/Library/WeChatKeyboardTuner/backup")
    static let appSupport = URL(fileURLWithPath: "/var/mobile/Library/WeChatKeyboardTuner")
    static let fileListName = "filelist.txt"

    /// 定位 wxkb.app/PlugIns/wxkb_plugin.appex
    static func locatePluginDirectory() -> URL? {
        let roots = [
            "/var/containers/Bundle/Application",
            "/private/var/containers/Bundle/Application",
            "/var/jb/var/containers/Bundle/Application"
        ]
        let fm = FileManager.default
        for root in roots {
            guard let uuids = try? fm.contentsOfDirectory(atPath: root) else { continue }
            for uuid in uuids {
                let candidate = URL(fileURLWithPath: root)
                    .appendingPathComponent(uuid)
                    .appendingPathComponent("wxkb.app/PlugIns/wxkb_plugin.appex")
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: candidate.path, isDirectory: &isDir), isDir.boolValue {
                    return candidate
                }
            }
        }
        return nil
    }

    /// 插件目录中的 *.ini 文件
    static func iniFiles(in pluginDir: URL) -> [URL] {
        guard let files = try? FileManager.default.contentsOfDirectory(
            at: pluginDir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
        ) else { return [] }
        return files.filter { $0.pathExtension.lowercased() == "ini" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// appex 内可被替换的图片资源信息
    struct ImageAssetInfo: Identifiable, Hashable {
        var id: String { relativePath }
        let relativePath: String
        let fileSize: Int
        let pixelSize: CGSize?

        var isBackgroundCandidate: Bool {
            relativePath.hasPrefix("Background_Files/") ||
            relativePath.localizedCaseInsensitiveContains("bg") ||
            relativePath.localizedCaseInsensitiveContains("background") ||
            relativePath.localizedCaseInsensitiveContains("skin")
        }
        var isLogoCandidate: Bool {
            let p = relativePath.lowercased()
            return p.contains("logo") || p.contains("icon") || p.contains("wechat")
        }
        var displayName: String { (relativePath as NSString).lastPathComponent }
    }

    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp", "gif", "heic", "tiff", "bmp"]

    static func imageAssets(in pluginDir: URL) -> [ImageAssetInfo] {
        let fm = FileManager.default
        var result: [ImageAssetInfo] = []
        // 递归扫描 appex 内图片资源（最多 4 层），避免漏掉 Background_Files 等子目录
        func scan(_ dir: URL, depth: Int) {
            guard depth <= 4,
                  let files = try? fm.contentsOfDirectory(
                      at: dir, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                      options: [.skipsHiddenFiles]
                  ) else { return }
            for file in files {
                let isDir = (try? file.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                if isDir {
                    scan(file, depth: depth + 1)
                } else if imageExtensions.contains(file.pathExtension.lowercased()) {
                    let rel = file.path.replacingOccurrences(of: pluginDir.path + "/", with: "")
                    let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                    let pixels = UIImage(contentsOfFile: file.path)?.size
                    result.append(ImageAssetInfo(relativePath: rel, fileSize: size, pixelSize: pixels))
                }
            }
        }
        scan(pluginDir, depth: 0)
        return result.sorted { $0.relativePath < $1.relativePath }
    }

    /// 背景候选：大尺寸图片优先，背景关键词优先，但列出 appex 内全部图片以免漏掉真实背景文件
    static func backgroundCandidates(in pluginDir: URL) -> [ImageAssetInfo] {
        func area(_ a: ImageAssetInfo) -> Int {
            Int((a.pixelSize?.width ?? 0) * (a.pixelSize?.height ?? 0))
        }
        return imageAssets(in: pluginDir).sorted { a, b in
            if a.isBackgroundCandidate != b.isBackgroundCandidate {
                return a.isBackgroundCandidate
            }
            let aa = area(a), ba = area(b)
            if aa != ba { return aa > ba }
            return a.relativePath < b.relativePath
        }
    }

    /// 一键诊断：插件路径、style.ini 生效色值、进程列表、图片资源清单（不写任何文件）
    static func fullDiagnosticReport(in pluginDir: URL) -> String {
        var out = "插件目录：\(pluginDir.path)\n\n"
        out += "=== 进程 ===\n" + processReport() + "\n\n"
        out += "=== style.ini 关键色值 ===\n"
        let style = pluginDir.appendingPathComponent("style.ini")
        if let text = try? String(contentsOf: style, encoding: .utf8) {
            for line in text.split(separator: "\n") {
                let s = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if s.hasPrefix("[") || s.hasPrefix("BG=") || s.hasPrefix("HLBG=") ||
                   s.hasPrefix("TINT=") || s.hasPrefix("STINT=") {
                    out += s + "\n"
                }
            }
        } else {
            out += "读取 style.ini 失败\n"
        }
        out += "\n=== appex 图片资源（按尺寸排序，前 40） ===\n"
        for a in backgroundCandidates(in: pluginDir).prefix(40) {
            let dim = a.pixelSize.map { "\(Int($0.width))x\(Int($0.height))" } ?? "?"
            out += "\(a.relativePath) · \(a.fileSize / 1024)KB · \(dim)\n"
        }
        return out
    }

    /// 批量覆盖目标：背景关键词图片 + 尺寸最大的图片，确保命中真实背景文件
    static func backgroundBatchTargets(in pluginDir: URL, limit: Int = 24) -> [ImageAssetInfo] {
        return Array(backgroundCandidates(in: pluginDir).prefix(limit))
    }

    /// 应用后回读目标文件信息，确认图片确实写入 appex
    static func assetWriteInfo(relativePath: String, in pluginDir: URL) -> String? {
        let url = pluginDir.appendingPathComponent(relativePath)
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber,
              let date = attrs[.modificationDate] as? Date else { return nil }
        let tf = DateFormatter()
        tf.dateFormat = "HH:mm:ss"
        return "\(relativePath) · \(size.intValue / 1024) KB · \(tf.string(from: date))"
    }

    /// 诊断报告：列出 appex、主 wxkb.app 及相关容器目录内的图片，便于定位真实背景资源
    static func diagnosticImageReport(in pluginDir: URL) -> String {
        let fm = FileManager.default
        var out = ""
        func scan(_ dir: URL, label: String, prefix: String, depth: Int, limit: Int) {
            guard depth <= 3 else { return }
            let files = (try? fm.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey],
                options: [.skipsHiddenFiles]
            )) ?? []
            for file in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                if out.count > 16000 { return }
                let isDir = (try? file.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                if isDir {
                    scan(file, label: label, prefix: prefix + file.lastPathComponent + "/",
                         depth: depth + 1, limit: limit)
                } else if imageExtensions.contains(file.pathExtension.lowercased()) {
                    let size = (try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
                    let px = UIImage(contentsOfFile: file.path)?.size
                    let dim = px.map { "\(Int($0.width))x\(Int($0.height))" } ?? "?"
                    out += "[\(label)] \(prefix)\(file.lastPathComponent) · \(size / 1024)KB · \(dim)\n"
                }
            }
        }
        scan(pluginDir, label: "appex", prefix: "", depth: 0, limit: 0)
        let appDir = pluginDir.deletingLastPathComponent().deletingLastPathComponent()
        if appDir.lastPathComponent == "wxkb.app" {
            scan(appDir, label: "wxkb.app", prefix: "", depth: 0, limit: 0)
        }
        let libDir = URL(fileURLWithPath: "/var/mobile/Library")
        if let entries = try? fm.contentsOfDirectory(atPath: libDir.path) {
            for name in entries where name.lowercased().contains("wxkb")
                                     || name.lowercased().contains("wechatkeyboard") {
                let dir = libDir.appendingPathComponent(name)
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue {
                    scan(dir, label: "Library/\(name)", prefix: "", depth: 0, limit: 0)
                }
            }
        }
        return out.isEmpty ? "未扫描到任何图片资源" : out
    }

    static var isRoot: Bool { getuid() == 0 }

    /// 首次备份原始 ini / 图片资源（只备份一次，不覆盖），并生成 filelist.txt
    static func ensureBackup(pluginDir: URL) throws {
        let fm = FileManager.default
        try? fm.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        let marker = backupRoot.appendingPathComponent(".backup_done")
        let listURL = backupRoot.appendingPathComponent(fileListName)
        guard !fm.fileExists(atPath: marker.path) else { return }
        // 旧版本安装的 backup 目录可能属主为 root；写入失败也不能阻断配色与短语应用
        guard (try? fm.createDirectory(at: backupRoot, withIntermediateDirectories: true)) != nil else { return }

        // 仅预备份体积很小的 ini；图片在 applyAsset 覆盖前逐张增量备份，
        // 避免首次启动或安装时全量拷贝 appex 资源造成长时间卡顿
        var relativePaths: [String] = []
        for ini in iniFiles(in: pluginDir) {
            relativePaths.append(ini.lastPathComponent)
        }

        for rel in relativePaths {
            let src = pluginDir.appendingPathComponent(rel)
            let dst = backupRoot.appendingPathComponent(rel)
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !fm.fileExists(atPath: dst.path) {
                try fm.copyItem(at: src, to: dst)
            }
        }
        try? relativePaths.joined(separator: "\n").write(to: listURL, atomically: true, encoding: .utf8)
        try? Data("backup".utf8).write(to: marker)
    }

    /// 按备份清单恢复默认 ini 与图片资源
    static func restoreFromBackup(pluginDir: URL) throws {
        let fm = FileManager.default
        let listURL = backupRoot.appendingPathComponent(fileListName)
        guard fm.fileExists(atPath: listURL.path) else {
            throw NSError(domain: "WeChatKeyboardTuner", code: 404,
                          userInfo: [NSLocalizedDescriptionKey: "未找到原始备份，无法还原"])
        }
        let list = try String(contentsOf: listURL, encoding: .utf8)
            .split(separator: "\n").map(String.init).filter { !$0.isEmpty }
        for rel in list {
            let src = backupRoot.appendingPathComponent(rel)
            let dst = pluginDir.appendingPathComponent(rel)
            guard fm.fileExists(atPath: src.path) else { continue }
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: dst.path) {
                try fm.removeItem(at: dst)
            }
            try fm.copyItem(at: src, to: dst)
        }
        // 清除本工具新增的临时图片
        if let files = try? fm.contentsOfDirectory(atPath: pluginDir.path) {
            for name in files where name.hasPrefix("wxkb_tuner_") {
                try? fm.removeItem(at: pluginDir.appendingPathComponent(name))
            }
        }
        reSignPluginIfNeeded(pluginDir: pluginDir)
    }

    /// 将单张图片追加到卸载还原清单（覆盖前增量备份，避免安装时预拷贝全部图片）
    private static func appendBackupListIfNeeded(_ rel: String) {
        let listURL = backupRoot.appendingPathComponent(fileListName)
        guard FileManager.default.fileExists(atPath: listURL.path) else { return }
        guard let text = try? String(contentsOf: listURL, encoding: .utf8) else { return }
        let lines = text.split(separator: "\n").map(String.init)
        guard !lines.contains(rel) else { return }
        var updated = lines
        updated.append(rel)
        try? updated.joined(separator: "\n").write(to: listURL, atomically: true, encoding: .utf8)
    }

    /// 将暂存图片写入 appex 中指定的目标文件；覆盖前先备份原始文件供卸载还原
    static func applyAsset(stagedFileName: String, targetRelativePath: String,
                           pluginDir: URL) throws {
        let staged = KeyboardConfig.documentsDir.appendingPathComponent(stagedFileName)
        guard let data = try? Data(contentsOf: staged) else {
            throw NSError(domain: "WeChatKeyboardTuner", code: 405,
                          userInfo: [NSLocalizedDescriptionKey: "暂存图片不存在"])
        }
        try applyImageData(data, targetRelativePath: targetRelativePath, pluginDir: pluginDir)
    }

    /// 写入图片数据并校验可被系统解码；覆盖前逐张增量备份供卸载还原
    static func applyImageData(_ data: Data, targetRelativePath: String,
                               pluginDir: URL) throws {
        guard UIImage(data: data) != nil else {
            throw NSError(domain: "WeChatKeyboardTuner", code: 406,
                          userInfo: [NSLocalizedDescriptionKey: "图片数据无法解码（\(targetRelativePath)）"])
        }
        let target = pluginDir.appendingPathComponent(targetRelativePath)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: target.path) {
            // 增量备份失败不应阻断应用流程（例如旧版本安装的 backup 目录属主仍为 root）
            let backup = backupRoot.appendingPathComponent(targetRelativePath)
            if (try? FileManager.default.createDirectory(at: backup.deletingLastPathComponent(),
                                                         withIntermediateDirectories: true)) != nil,
               !FileManager.default.fileExists(atPath: backup.path),
               (try? FileManager.default.copyItem(at: target, to: backup)) != nil {
                appendBackupListIfNeeded(targetRelativePath)
            }
            try FileManager.default.removeItem(at: target)
        }
        try data.write(to: target, options: .atomic)
        guard UIImage(contentsOfFile: target.path) != nil else {
            throw NSError(domain: "WeChatKeyboardTuner", code: 407,
                          userInfo: [NSLocalizedDescriptionKey: "写入后校验失败（\(targetRelativePath)）"])
        }
    }

    /// iOS Foundation 不提供 Process，使用 POSIX posix_spawn 调用越狱工具
    @discardableResult
    private static func runExecutable(_ path: String, arguments: [String]) -> Bool {
        var pid: pid_t = 0
        var argv: [UnsafeMutablePointer<CChar>?] = [strdup(path)]
        argv.append(contentsOf: arguments.map { strdup($0) })
        argv.append(nil)
        defer { for p in argv { free(p) } }
        guard posix_spawn(&pid, path, nil, nil, &argv, nil) == 0 else { return false }
        var status: Int32 = 0
        _ = waitpid(pid, &status, 0)
        return true
    }

    /// 修改 appex 内文件后尝试伪签，兼容 iOS 16.2 的代码签名校验
    @discardableResult
    static func reSignPluginIfNeeded(pluginDir: URL) -> Bool {
        let ldidCandidates = ["/var/jb/usr/bin/ldid", "/usr/bin/ldid"]
        guard let ldid = ldidCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return false
        }
        return runExecutable(ldid, arguments: ["-S", pluginDir.path])
    }

    /// 读取 style.ini 当前普通键背景值，用于验证配色是否真正写入
    static func currentNormalKeyBG(in pluginDir: URL) -> String? {
        let url = pluginDir.appendingPathComponent("style.ini")
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        return INIDocument(text: text).value(in: "STYLE_NORMAL", key: "BG")
    }

    /// 通过 posix_spawn 执行命令并捕获标准输出（iOS 禁用 popen / NSTask）
    private static func runExecutableOutput(_ path: String, arguments: [String]) -> String? {
        var pid: pid_t = 0
        var argv: [UnsafeMutablePointer<CChar>?] = [strdup(path)]
        argv.append(contentsOf: arguments.map { strdup($0) })
        argv.append(nil)
        defer { for p in argv { free(p) } }

        var fd = [Int32](repeating: 0, count: 2)
        guard pipe(&fd) == 0 else { return nil }
        var actions: posix_spawn_file_actions_t? = nil
        guard posix_spawn_file_actions_init(&actions) == 0 else {
            close(fd[0]); close(fd[1]); return nil
        }
        defer { posix_spawn_file_actions_destroy(&actions) }
        _ = posix_spawn_file_actions_addclose(&actions, fd[0])
        _ = posix_spawn_file_actions_adddup2(&actions, fd[1], 1)
        _ = posix_spawn_file_actions_addclose(&actions, fd[1])
        guard posix_spawn(&pid, path, &actions, nil, &argv, nil) == 0 else {
            close(fd[0]); close(fd[1]); return nil
        }
        close(fd[1])
        var data = Data()
        var buf = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(fd[0], &buf, buf.count)
            if n <= 0 { break }
            data.append(buf, count: n)
        }
        close(fd[0])
        _ = waitpid(pid, nil, 0)
        return String(data: data, encoding: .utf8)
    }

    /// 枚举当前运行的微信输入法相关进程（返回 PID 与进程名，用于精确结束）
    private static func runningWXKBProcesses() -> [(pid: String, comm: String)] {
        let psCandidates = ["/var/jb/usr/bin/ps", "/usr/bin/ps", "/bin/ps"]
        guard let ps = psCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }),
              let output = runExecutableOutput(ps, arguments: ["-axo", "pid=,comm=,args="]) else {
            return []
        }
        let selfPID = String(getpid())
        let selfExec = (Bundle.main.executableURL?.lastPathComponent ?? "")
        var result: [(String, String)] = []
        var seen = Set<String>()
        for line in output.split(separator: "\n") {
            let lower = line.lowercased()
            guard lower.contains("wxkb") || lower.contains("wechatkeyboard") else { continue }
            let parts = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard parts.count >= 2, let pid = Int32(parts[0]) else { continue }
            let comm = parts[1]
            guard parts[0] != selfPID, comm != selfExec,
                  !comm.hasPrefix("WeChatKeyboardTuner") else { continue }
            if seen.insert(parts[0]).inserted {
                result.append((parts[0], comm))
            }
        }
        return result
    }

    /// 供诊断使用：当前 wxkb 相关进程列表
    static func processReport() -> String {
        let items = runningWXKBProcesses()
        return items.isEmpty ? "未检测到 wxkb 进程" : items.map { "PID \($0.pid) \($0.comm)" }.joined(separator: "\n")
    }

    /// 重启微信输入法的主进程与键盘扩展进程，让 ini / 图片改动生效。
    /// 直接按 PID kill -9，避免 killall 进程名截断或不匹配导致扩展常驻内存。
    static func restartKeyboard() {
        let killers = ["/var/jb/usr/bin/kill", "/usr/bin/kill", "/bin/kill"]
        guard let killer = killers.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return
        }
        for proc in runningWXKBProcesses() {
            _ = runExecutable(killer, arguments: ["-9", proc.pid])
        }
        // 兜底：ps 不可用或进程名匹配时补一次 killall
        let killalls = ["/var/jb/usr/bin/killall", "/usr/bin/killall", "/bin/killall"]
        if let killall = killalls.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) {
            for name in ["wxkb", "wxkb_plugin", "WeChatKeyboard"] {
                _ = runExecutable(killall, arguments: ["-9", name])
            }
        }
    }
}
