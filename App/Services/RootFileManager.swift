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
            relativePath.localizedCaseInsensitiveContains("background")
        }
        var isLogoCandidate: Bool {
            relativePath.localizedCaseInsensitiveContains("logo")
        }
        var displayName: String { (relativePath as NSString).lastPathComponent }
    }

    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp"]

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

    static var isRoot: Bool { getuid() == 0 }

    /// 首次备份原始 ini / 图片资源（只备份一次，不覆盖），并生成 filelist.txt
    static func ensureBackup(pluginDir: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: backupRoot, withIntermediateDirectories: true)
        let marker = backupRoot.appendingPathComponent(".backup_done")
        let listURL = backupRoot.appendingPathComponent(fileListName)
        guard !fm.fileExists(atPath: marker.path) else { return }

        var relativePaths: [String] = []
        for ini in iniFiles(in: pluginDir) {
            relativePaths.append(ini.lastPathComponent)
        }
        for asset in imageAssets(in: pluginDir) {
            relativePaths.append(asset.relativePath)
        }

        for rel in relativePaths {
            let src = pluginDir.appendingPathComponent(rel)
            let dst = backupRoot.appendingPathComponent(rel)
            try fm.createDirectory(at: dst.deletingLastPathComponent(), withIntermediateDirectories: true)
            if !fm.fileExists(atPath: dst.path) {
                try fm.copyItem(at: src, to: dst)
            }
        }
        try relativePaths.joined(separator: "\n").write(to: listURL, atomically: true, encoding: .utf8)
        try Data("backup".utf8).write(to: marker)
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

    /// 将暂存图片写入 appex 中指定的目标文件
    static func applyAsset(stagedFileName: String, targetRelativePath: String,
                           pluginDir: URL) throws {
        let staged = KeyboardConfig.documentsDir.appendingPathComponent(stagedFileName)
        guard FileManager.default.fileExists(atPath: staged.path) else {
            throw NSError(domain: "WeChatKeyboardTuner", code: 405,
                          userInfo: [NSLocalizedDescriptionKey: "暂存图片不存在"])
        }
        let target = pluginDir.appendingPathComponent(targetRelativePath)
        try FileManager.default.createDirectory(at: target.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: target.path) {
            try FileManager.default.removeItem(at: target)
        }
        try FileManager.default.copyItem(at: staged, to: target)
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
    static func reSignPluginIfNeeded(pluginDir: URL) {
        let ldidCandidates = ["/var/jb/usr/bin/ldid", "/usr/bin/ldid"]
        guard let ldid = ldidCandidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return
        }
        _ = runExecutable(ldid, arguments: ["-S", pluginDir.path])
    }

    /// 立即重启微信输入法进程，让 ini 改动生效
    static func restartKeyboard() {
        let cmds = [
            ("/var/jb/usr/bin/killall", ["wxkb"]),
            ("/usr/bin/killall", ["wxkb"])
        ]
        for (path, args) in cmds where FileManager.default.isExecutableFile(atPath: path) {
            if runExecutable(path, arguments: args) { break }
        }
    }
}
