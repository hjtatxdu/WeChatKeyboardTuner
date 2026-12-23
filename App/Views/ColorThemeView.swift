import SwiftUI
import UIKit

struct ColorThemeView: View {
    @EnvironmentObject var store: TunerStore
    @State private var mode: ColorMode = .light
    @State private var diskBG: String = ""

    enum ColorMode: String, CaseIterable {
        case light = "浅色"
        case dark = "深色"
    }

    private var palette: KeyboardPalette {
        mode == .light ? store.config.lightPalette : store.config.darkPalette
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Text("当前 style.ini 普通键 BG")
                    Spacer()
                    Text(diskBG.isEmpty ? "未读取" : diskBG)
                        .font(.caption.monospaced()).foregroundColor(.secondary)
                }
            }

            Section("8 个推荐配色（点选即应用）") {
                ForEach(ThemePreset.presets) { preset in
                    Button {
                        store.config.presetID = preset.id
                        store.config.lightPalette = preset.light
                        store.config.darkPalette = preset.dark
                        store.config.save()
                        store.apply()
                        refreshDiskBG()
                    } label: {
                        HStack(spacing: 10) {
                            // 三个色块严格对应真机 style.ini：普通键 / 功能键 / 发送键
                            HStack(spacing: 2) {
                                Color(hex: preset.light.key).frame(width: 20, height: 38)
                                Color(hex: preset.light.functionKey).frame(width: 20, height: 38)
                                Color(hex: preset.light.accent).frame(width: 20, height: 38)
                            }
                            .cornerRadius(6)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.name).font(.subheadline).fontWeight(.medium)
                                Text(preset.subtitle).font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            if store.config.presetID == preset.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundColor(Color(hex: "#07C160"))
                            }
                        }
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        // 让整行（含右侧空白与勾选区域）都可点击，而不只是左侧色块
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            Section {
                Picker("编辑外观", selection: $mode) {
                    ForEach(ColorMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                // 浅色/深色实时预览
                HStack(spacing: 6) {
                    previewKey("A", bg: palette.key, fg: palette.text)
                    previewKey("符", bg: palette.functionKey, fg: palette.text)
                    previewKey("发送", bg: palette.accent, fg: "#FEFEFE")
                }
                .padding(8)
                .background(palette.bgColor.opacity(mode == .dark ? 0.75 : 1))
                .cornerRadius(12)
            }

            Section("\(mode.rawValue)细节微调") {
                colorRow("普通键背景", value: binding(\.key))
                colorRow("普通键按下", value: binding(\.keyHighlight))
                colorRow("功能键背景", value: binding(\.functionKey))
                colorRow("功能键按下", value: binding(\.functionHighlight))
                colorRow("强调色", value: binding(\.accent))
                colorRow("文字/图标", value: binding(\.text))
                colorRow("次级文字", value: binding(\.secondaryText))
            }

            Section {
                HStack {
                    Text("深色键透明度")
                    Spacer()
                    Text("\(Int(Double(Int(store.config.darkKeyAlpha, radix: 16) ?? 102) * 100 / 255))%")
                        .font(.caption.monospaced()).foregroundColor(.secondary)
                }
                Slider(value: Binding(
                    get: { Double(Int(store.config.darkKeyAlpha, radix: 16) ?? 102) / 255 },
                    set: {
                        store.config.darkKeyAlpha = String(format: "%02X", Int($0 * 255))
                        store.config.save()
                    }
                ), in: 0.05...1.0)
                Text("对应 style.ini 中深色值的后缀（默认 66 ≈ 40%，可透出壁纸）。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
        .onAppear { refreshDiskBG() }
    }

    private func refreshDiskBG() {
        guard let dir = store.pluginDir else { return }
        diskBG = RootFileManager.currentNormalKeyBG(in: dir) ?? "未读取"
    }

    private func previewKey(_ title: String, bg: String, fg: String) -> some View {
        Text(title)
            .font(.caption.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 34)
            .background(Color(hex: bg))
            .foregroundColor(Color(hex: fg))
            .cornerRadius(6)
    }

    private func binding(_ keyPath: WritableKeyPath<KeyboardPalette, String>) -> Binding<String> {
        Binding(
            get: { mode == .light ? store.config.lightPalette[keyPath: keyPath]
                                  : store.config.darkPalette[keyPath: keyPath] },
            set: {
                if mode == .light { store.config.lightPalette[keyPath: keyPath] = $0 }
                else { store.config.darkPalette[keyPath: keyPath] = $0 }
                store.config.save()
            }
        )
    }

    private func colorRow(_ title: String, value: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            ColorPicker("", selection: Binding(
                get: { Color(hex: value.wrappedValue) },
                set: { ui in
                    guard let cg = UIColor(ui).cgColor.components, cg.count >= 3 else { return }
                    value.wrappedValue = String(format: "#%02X%02X%02X",
                                                Int(cg[0] * 255), Int(cg[1] * 255), Int(cg[2] * 255))
                }
            ), supportsOpacity: false)
            .labelsHidden()
            Text(value.wrappedValue)
                .font(.caption.monospaced())
                .foregroundColor(.secondary)
        }
    }
}
