import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: TunerStore
    @State private var showingRestoreAlert = false
    @State private var showingDiagnostics = false
    @State private var diagnosticsText = ""
    @State private var tabSelection = 0

    var body: some View {
        NavigationStack {
            TabView(selection: $tabSelection) {
                PhraseEditorView(tabSelection: $tabSelection).tabItem {
                    Label("快捷短语", systemImage: "text.bubble")
                }.tag(0)
                ColorThemeView().tabItem {
                    Label("深浅配色", systemImage: "palette")
                }.tag(1)
                ImageAssetView().tabItem {
                    Label("图标与背景", systemImage: "photo.on.rectangle")
                }.tag(2)
                SettingsView().tabItem {
                    Label("状态", systemImage: "gearshape")
                }.tag(3)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    Text(store.status)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                    HStack(spacing: 12) {
                        Button("还原默认") { showingRestoreAlert = true }
                            .buttonStyle(.bordered)
                        Button("应用修改") { store.apply() }
                            .buttonStyle(.borderedProminent)
                            .tint(Color(hex: "#07C160"))
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical, 10)
                .background(.bar)
            }
            .navigationTitle("微信键盘调整")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("诊断") {
                        if let dir = store.pluginDir {
                            diagnosticsText = INIStore.dumpFields(pluginDir: dir)
                            showingDiagnostics = true
                        }
                    }
                }
            }
        }
        .alert("确认还原默认？", isPresented: $showingRestoreAlert) {
            Button("取消", role: .cancel) {}
            Button("还原", role: .destructive) { store.restore() }
        } message: {
            Text("将从安装时备份的原始 ini 与资源恢复微信输入法默认状态。")
        }
        .sheet(isPresented: $showingDiagnostics) {
            NavigationStack {
                ScrollView {
                    Text(diagnosticsText.isEmpty ? "暂无 ini 内容" : diagnosticsText)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .padding()
                }
                .navigationTitle("ini 字段诊断")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { showingDiagnostics = false }
                    }
                }
            }
        }
    }
}
