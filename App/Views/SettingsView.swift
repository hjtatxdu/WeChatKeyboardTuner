import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var store: TunerStore
    @State private var showingFullDiagnostics = false
    @State private var fullDiagnosticsText = ""

    var body: some View {
        List {
            Section("环境检测") {
                statusRow("root 权限", value: store.isRoot ? "已获取" : "未获取（需 deb 安装）")
                statusRow("插件目录", value: store.pluginDir?.path ?? "未找到")
                statusRow("原始备份", value: store.backupReady ? "已就绪" : "未就绪")
                if let dir = store.pluginDir {
                    statusRow("ini 文件", value: RootFileManager.iniFiles(in: dir)
                        .map(\.lastPathComponent).joined(separator: ", "))
                    statusRow("图片资源", value: "\(RootFileManager.imageAssets(in: dir).count) 个")
                }
            }

            if let dir = store.pluginDir {
                Section("生效验证") {
                    statusRow("当前普通键 BG", value: RootFileManager.currentNormalKeyBG(in: dir) ?? "未读取")
                    Button("强制重启微信输入法进程") { store.forceRestartKeyboard() }
                        .buttonStyle(.bordered)
                    Button("一键诊断（配色 / 进程 / 图片）") {
                        fullDiagnosticsText = RootFileManager.fullDiagnosticReport(in: dir)
                        showingFullDiagnostics = true
                    }
                    .buttonStyle(.bordered)
                    Text("若配色或图标仍未变化，请完全关闭正在输入的 App（从后台划掉）再重新打开键盘。iOS 键盘扩展由宿主 App 托管，进程重启后需要重新拉起。")
                        .font(.caption).foregroundColor(.secondary)
                }
            }

            Section("真实字段对照（依据真机样本）") {
                statusRow("长按短语", value: "[KEY_xxx] UPINPUT= (t9_number / t26_pinyin …)")
                statusRow("深浅配色", value: "style.ini 中 #浅色,#深色 双值")
                statusRow("键盘背景", value: "直接覆盖 Background_Files / 背景图片")
            }

            Section("卸载还原") {
                Text("本 App 以 deb 包安装：preinst/postinst 备份原始 ini 与全部图片资源到 filelist.txt；卸载时 postrm 按清单逐项还原，长按短语会恢复为安装前的默认 UPINPUT。App 内「还原默认」按钮可随时手动恢复。")
                    .font(.caption).foregroundColor(.secondary)
                Text("备份目录：\(RootFileManager.backupRoot.path)")
                    .font(.caption.monospaced()).foregroundColor(.secondary)
            }

            Section("关于") {
                Text("微信键盘调整 1.1.10 · iOS 16.2+ · 仅用于 Dopamine / rootless 越狱环境。非腾讯官方软件。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .sheet(isPresented: $showingFullDiagnostics) {
            NavigationStack {
                ScrollView {
                    Text(fullDiagnosticsText)
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding()
                }
                .navigationTitle("一键诊断")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { showingFullDiagnostics = false }
                    }
                }
            }
        }
    }

    private func statusRow(_ title: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundColor(.secondary)
            Spacer()
            Text(value).multilineTextAlignment(.trailing).font(.system(.caption, design: .monospaced))
        }
    }
}
