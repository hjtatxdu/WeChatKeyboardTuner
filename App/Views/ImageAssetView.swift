import SwiftUI
import PhotosUI

struct ImageAssetView: View {
    @EnvironmentObject var store: TunerStore
    @State private var iconItem: PhotosPickerItem?
    @State private var bgItem: PhotosPickerItem?
    @State private var customIconPath = ""
    @State private var customBgPath = ""
    @State private var message = ""
    @State private var showingAssetList = false

    private var assets: [RootFileManager.ImageAssetInfo] {
        guard let dir = store.pluginDir else { return [] }
        return RootFileManager.imageAssets(in: dir)
    }
    private var iconCandidates: [RootFileManager.ImageAssetInfo] {
        let logos = assets.filter(\.isLogoCandidate)
        let list = logos.isEmpty ? assets : logos
        // logo 名称优先，其次按尺寸从小到大（左上角图标通常较小）
        return Array(list.sorted { a, b in
            let aLogo = a.relativePath.lowercased().contains("logo")
            let bLogo = b.relativePath.lowercased().contains("logo")
            if aLogo != bLogo { return aLogo }
            let aw = a.pixelSize?.width ?? 0, bw = b.pixelSize?.width ?? 0
            if abs(aw - bw) > 1 { return aw < bw }
            return a.relativePath < b.relativePath
        }.prefix(40))
    }
    private var bgCandidates: [RootFileManager.ImageAssetInfo] {
        let bgs = assets.filter(\.isBackgroundCandidate)
        return bgs.isEmpty ? Array(assets.prefix(40)) : Array(bgs.prefix(40))
    }

    var body: some View {
        List {
            assetSection(
                kind: "icon", title: "左上角微信输入法图标",
                candidates: iconCandidates,
                customPath: $customIconPath,
                pickerItem: $iconItem,
                builtins: ImageTools.builtinAssets(kind: "icon"),
                selectedTarget: store.config.customIconTarget?.relativePath,
                preview: ImageTools.stagedImage(store.config.pendingIconFile),
                pluginDir: store.pluginDir,
                tip: "居中裁切为 180×180，保留透明通道；点击缩略图或菜单选择左上角真正显示的 logo 文件覆盖。"
            )

            assetSection(
                kind: "background", title: "键盘背景图片",
                candidates: bgCandidates,
                customPath: $customBgPath,
                pickerItem: $bgItem,
                builtins: ImageTools.builtinAssets(kind: "background"),
                selectedTarget: store.config.customBackgroundTarget?.relativePath,
                preview: ImageTools.stagedImage(store.config.pendingBackgroundFile),
                pluginDir: store.pluginDir,
                tip: "等比缩放长边至 2048px；优先选择 Background_Files 内或名称含 bg/background 的资源覆盖。"
            )

            if !message.isEmpty {
                Section { Text(message).font(.caption).foregroundColor(.secondary) }
            }

            Section {
                Button("查看 appex 内全部图片资源（\(assets.count) 个）") {
                    showingAssetList = true
                }
                Text("真机样本中，图标与背景并非由 ini 字段指定，而是直接替换 wxkb_plugin.appex 内的图片资源。请在上方选择要覆盖的目标文件，并从相册或内置常用图片中选取；点「应用修改」后写入，卸载 deb 时 postrm 按备份清单自动还原。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .sheet(isPresented: $showingAssetList) {
            NavigationStack {
                List {
                    ForEach(assets) { asset in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(asset.relativePath).font(.caption.monospaced())
                            Text("\(asset.fileSize / 1024) KB · \(asset.pixelSize.map { "\(Int($0.width))×\(Int($0.height))" } ?? "未知尺寸")")
                                .font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    if assets.isEmpty {
                        Text("未扫描到图片").foregroundColor(.secondary)
                    }
                }
                .navigationTitle("appex 图片资源")
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") { showingAssetList = false }
                    }
                }
            }
        }
    }

    private func builtinStrip(_ builtins: [String], kind: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("内置常用图片（点选即用，共 \(builtins.count) 张）")
                .font(.caption.weight(.semibold)).foregroundColor(Color(hex: "#047842"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(builtins, id: \.self) { name in
                        Button {
                            useBuiltin(name, kind: kind)
                        } label: {
                            VStack(spacing: 4) {
                                if let img = ImageTools.loadBuiltin(name) {
                                    Image(uiImage: img)
                                        .resizable().scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipped().cornerRadius(8)
                                        .overlay(RoundedRectangle(cornerRadius: 8)
                                            .stroke(kind == "icon" ? Color(hex: "#07C160")
                                                                  : Color.primary.opacity(0.15),
                                                    lineWidth: 1))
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

    private func previewRow(kind: String, preview: UIImage?, pickerItem: Binding<PhotosPickerItem?>) -> some View {
        HStack(spacing: 14) {
            if let img = preview {
                Image(uiImage: img)
                    .resizable().scaledToFit()
                    .frame(width: kind == "icon" ? 64 : 96, height: 64)
                    .cornerRadius(10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(hex: "#E8F7F0"))
                    .frame(width: kind == "icon" ? 64 : 96, height: 64)
                    .overlay(Image(systemName: kind == "icon" ? "app.badge" : "rectangle.on.rectangle")
                        .foregroundColor(Color(hex: "#07C160")))
            }
            VStack(alignment: .leading, spacing: 6) {
                PhotosPicker(selection: pickerItem, matching: .images) {
                    Label("从相册选择图片", systemImage: "photo")
                }
                Text("先在下方选定要覆盖的目标文件")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func assetSection(
        kind: String, title: String,
        candidates: [RootFileManager.ImageAssetInfo],
        customPath: Binding<String>,
        pickerItem: Binding<PhotosPickerItem?>,
        builtins: [String],
        selectedTarget: String?,
        preview: UIImage?,
        pluginDir: URL?,
        tip: String
    ) -> some View {
        Section(title) {
            if !builtins.isEmpty {
                builtinStrip(builtins, kind: kind)
            }
            previewRow(kind: kind, preview: preview, pickerItem: pickerItem)

            if !candidates.isEmpty {
                candidateStrip(candidates, selectedTarget: selectedTarget,
                               pluginDir: pluginDir, kind: kind)
                Picker("覆盖目标文件（\(candidates.count) 个）", selection: Binding(
                    get: { selectedTarget ?? "" },
                    set: { setTarget(kind: kind, path: $0) }
                )) {
                    Text("未选择").tag("")
                    ForEach(candidates) { asset in
                        Text("\(asset.displayName) (\(asset.fileSize / 1024) KB)").tag(asset.relativePath)
                    }
                }
                .pickerStyle(.menu)
            } else {
                Text("未在 appex 内扫描到图片资源，请在下方手动填写目标相对路径")
                    .font(.caption).foregroundColor(.orange)
            }

            HStack {
                TextField("或手动输入相对路径", text: customPath,
                          onCommit: { setTarget(kind: kind, path: customPath.wrappedValue) })
                    .font(.caption.monospaced())
                Button("指定") { setTarget(kind: kind, path: customPath.wrappedValue) }
                    .buttonStyle(.bordered)
                    .font(.caption)
            }

            if let target = selectedTarget {
                Text("将覆盖：\(target)").font(.caption.monospaced()).foregroundColor(Color(hex: "#047842"))
            }
            Text(tip).font(.caption).foregroundColor(.secondary)
        }
        .onChange(of: pickerItem.wrappedValue) { item in
            guard let item else { return }
            Task {
                guard let image = await ImageTools.loadImage(from: item) else { return }
                stageImage(image, kind: kind)
            }
        }
    }

    private func candidateStrip(_ candidates: [RootFileManager.ImageAssetInfo],
                                selectedTarget: String?,
                                pluginDir: URL?,
                                kind: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("点击缩略图指定覆盖目标（显示前 \(min(candidates.count, 16)) 个）")
                .font(.caption.weight(.semibold)).foregroundColor(Color(hex: "#047842"))
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(candidates.prefix(16)) { asset in
                        Button {
                            setTarget(kind: kind, path: asset.relativePath)
                        } label: {
                            VStack(spacing: 2) {
                                Group {
                                    if let dir = pluginDir,
                                       let img = UIImage(contentsOfFile:
                                        dir.appendingPathComponent(asset.relativePath).path) {
                                        Image(uiImage: img).resizable().scaledToFit()
                                    } else {
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(Color.primary.opacity(0.08))
                                    }
                                }
                                .frame(width: 48, height: 48)
                                .background(Color(hex: "#F2F2F2"))
                                .cornerRadius(6)
                                Text(asset.displayName).font(.caption2).lineLimit(1)
                                    .frame(width: 76)
                            }
                        }
                        .buttonStyle(.plain)
                        .overlay(RoundedRectangle(cornerRadius: 6)
                            .stroke(selectedTarget == asset.relativePath
                                    ? Color(hex: "#07C160") : Color.clear, lineWidth: 2))
                    }
                }
            }
        }
    }

    private func builtinLabel(_ name: String) -> String {
        let map: [String: String] = [
            "builtin_icon_wechat": "微信绿", "builtin_icon_star": "星标",
            "builtin_icon_heart": "爱心", "builtin_icon_cat": "猫咪",
            "builtin_bg_mist": "晨雾", "builtin_bg_night": "夜色",
            "builtin_bg_sakura": "樱花", "builtin_bg_cream": "奶油"
        ]
        return map[name] ?? name
    }

    private func setTarget(kind: String, path: String) {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let target = ImageTarget(relativePath: trimmed, kind: kind)
        if kind == "icon" { store.config.customIconTarget = target }
        else { store.config.customBackgroundTarget = target }
        if let staged = ImageTools.stagedImage(kind == "icon" ? store.config.pendingIconFile
                                                               : store.config.pendingBackgroundFile) {
            stageImage(staged, kind: kind)
        }
        store.config.save()
    }

    private func useBuiltin(_ name: String, kind: String) {
        guard let image = ImageTools.loadBuiltin(name) else { return }
        if store.config.customIconTarget == nil && kind == "icon" {
            let guess = iconCandidates.first(where: { $0.relativePath.lowercased().contains("logo") })
                ?? iconCandidates.first
            setTarget(kind: kind, path: guess?.relativePath ?? "icon_plus_logo@3x.png")
        }
        if store.config.customBackgroundTarget == nil && kind == "background" {
            let guess = bgCandidates.first(where: { $0.relativePath.hasPrefix("Background_Files/") })
                ?? bgCandidates.first
            setTarget(kind: kind, path: guess?.relativePath ?? "Background_Files/background.png")
        }
        stageImage(image, kind: kind)
        let target = kind == "icon" ? store.config.customIconTarget?.relativePath
                                    : store.config.customBackgroundTarget?.relativePath
        message = "已选用内置图片 \(name)，目标：\(target ?? "未指定")；请核对后点「应用修改」"
    }

    private func stageImage(_ image: UIImage, kind: String) {
        let target = kind == "icon" ? store.config.customIconTarget : store.config.customBackgroundTarget
        let ext = (target?.relativePath as NSString?)?.pathExtension.lowercased() ?? "png"
        let isIcon = kind == "icon"
        guard let data = ImageTools.prepare(from: image, targetExtension: ext,
                                            squareCrop: isIcon,
                                            maxSide: isIcon ? 180 : 2048) else { return }
        let fileName = (isIcon ? "pending_icon." : "pending_bg.") + (ext.isEmpty ? "png" : ext)
        do {
            try ImageTools.stage(data, name: fileName)
            if isIcon { store.config.pendingIconFile = fileName }
            else { store.config.pendingBackgroundFile = fileName }
            store.config.save()
            message = target == nil ? "图片已暂存，请先选择要覆盖的目标文件" : "图片已暂存，点「应用修改」生效"
        } catch {
            message = "暂存失败：\(error.localizedDescription)"
        }
    }
}
