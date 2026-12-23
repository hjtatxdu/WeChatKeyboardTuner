import SwiftUI
import PhotosUI

/// 仅保留键盘背景图片设置（v1.1.6 起移除左上角图标修改）
struct ImageAssetView: View {
    @EnvironmentObject var store: TunerStore
    @State private var bgItem: PhotosPickerItem?
    @State private var message = ""
    @State private var showingDiagnostics = false

    private var assets: [RootFileManager.ImageAssetInfo] {
        guard let dir = store.pluginDir else { return [] }
        return RootFileManager.imageAssets(in: dir)
    }
    private var bgCandidates: [RootFileManager.ImageAssetInfo] {
        guard let dir = store.pluginDir else { return [] }
        return Array(RootFileManager.backgroundCandidates(in: dir).prefix(80))
    }
    private var builtins: [String] { ImageTools.builtinAssets(kind: "background") }
    private var preview: UIImage? { ImageTools.stagedImage(store.config.pendingBackgroundFile) }
    private var selectedTarget: String? { store.config.customBackgroundTarget?.relativePath }

    var body: some View {
        List {
            Section("键盘背景图片") {
                if !builtins.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("内置常用背景（点选即用）")
                            .font(.caption.weight(.semibold)).foregroundColor(Color(hex: "#047842"))
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(builtins, id: \.self) { name in
                                    Button { useBuiltin(name) } label: {
                                        VStack(spacing: 4) {
                                            if let img = ImageTools.loadBuiltin(name) {
                                                Image(uiImage: img)
                                                    .resizable().scaledToFill()
                                                    .frame(width: 64, height: 64)
                                                    .clipped().cornerRadius(8)
                                                    .overlay(RoundedRectangle(cornerRadius: 8)
                                                        .stroke(Color.primary.opacity(0.15), lineWidth: 1))
                                            }
                                            Text(builtinLabel(name))
                                                .font(.caption2).foregroundColor(.secondary)
                                        }
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                HStack(spacing: 14) {
                    Group {
                        if let img = preview {
                            Image(uiImage: img).resizable().scaledToFit()
                        } else {
                            RoundedRectangle(cornerRadius: 10)
                                .fill(Color(hex: "#E8F7F0"))
                                .overlay(Image(systemName: "rectangle.on.rectangle")
                                    .foregroundColor(Color(hex: "#07C160")))
                        }
                    }
                    .frame(width: 96, height: 64)
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))

                    PhotosPicker(selection: $bgItem, matching: .images) {
                        Label("从相册选择图片", systemImage: "photo")
                    }
                }

                if !bgCandidates.isEmpty {
                    Picker("覆盖目标文件（\(bgCandidates.count) 个）", selection: Binding(
                        get: { selectedTarget ?? "" },
                        set: { setTarget($0) }
                    )) {
                        Text("未选择").tag("")
                        ForEach(bgCandidates) { asset in
                            Text("\(asset.displayName) (\(asset.fileSize / 1024) KB)").tag(asset.relativePath)
                        }
                    }
                    .pickerStyle(.menu)
                } else {
                    Text("未在 appex 内扫描到图片资源").font(.caption).foregroundColor(.orange)
                }

                if let target = selectedTarget {
                    Text("将覆盖：\(target)")
                        .font(.caption.monospaced()).foregroundColor(Color(hex: "#047842"))
                }
                Text("先点内置背景或相册图片，再确认覆盖目标文件，最后点底部「应用修改」。背景通常是尺寸最大的图片，列表已按大图优先排列。")
                    .font(.caption).foregroundColor(.secondary)
            }
            .onChange(of: bgItem) { item in
                guard let item else { return }
                Task {
                    guard let image = await ImageTools.loadImage(from: item) else { return }
                    stageImage(image)
                }
            }

            if !message.isEmpty {
                Section { Text(message).font(.caption).foregroundColor(.secondary) }
            }

            Section {
                Button("图片资源诊断（用于校准背景文件）") { showingDiagnostics = true }
            }
        }
        .sheet(isPresented: $showingDiagnostics) {
            NavigationStack {
                ScrollView {
                    Text(store.pluginDir.map {
                        RootFileManager.diagnosticImageReport(in: $0)
                    } ?? "未找到插件目录")
                        .font(.system(.caption2, design: .monospaced))
                        .textSelection(.enabled)
                        .padding()
                }
                .navigationTitle("图片资源诊断")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { showingDiagnostics = false }
                    }
                }
            }
        }
    }

    private func builtinLabel(_ name: String) -> String {
        let map: [String: String] = [
            "builtin_bg_mist": "晨雾", "builtin_bg_night": "夜色",
            "builtin_bg_sakura": "樱花", "builtin_bg_cream": "奶油"
        ]
        return map[name] ?? name
    }

    private func setTarget(_ path: String) {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        store.config.customBackgroundTarget = ImageTarget(relativePath: trimmed, kind: "background")
        if let staged = preview { stageImage(staged) }
        store.config.save()
    }

    private func useBuiltin(_ name: String) {
        guard let image = ImageTools.loadBuiltin(name) else { return }
        if store.config.customBackgroundTarget == nil {
            let guess = bgCandidates.first(where: { $0.relativePath.hasPrefix("Background_Files/") })
                ?? bgCandidates.first
            setTarget(guess?.relativePath ?? "Background_Files/background.png")
        }
        stageImage(image)
        message = "已选用内置背景 \(name)，目标：\(selectedTarget ?? "未指定")；点「应用修改」生效"
    }

    private func stageImage(_ image: UIImage) {
        let ext = (selectedTarget as NSString?)?.pathExtension.lowercased() ?? "png"
        guard let data = ImageTools.prepare(from: image, targetExtension: ext,
                                            squareCrop: false, maxSide: 2048) else { return }
        let fileName = "pending_bg." + (ext.isEmpty ? "png" : ext)
        do {
            try ImageTools.stage(data, name: fileName)
            store.config.pendingBackgroundFile = fileName
            store.config.save()
            message = selectedTarget == nil ? "图片已暂存，请先选择覆盖目标文件" : "图片已暂存，点「应用修改」生效"
        } catch {
            message = "暂存失败：\(error.localizedDescription)"
        }
    }
}
