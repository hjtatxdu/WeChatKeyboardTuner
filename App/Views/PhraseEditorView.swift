import SwiftUI

struct PhraseEditorView: View {
    @EnvironmentObject var store: TunerStore
    @Binding var tabSelection: Int
    @State private var target = "t9_number"
    @State private var newKey = "1"
    @State private var newPhrase = ""

    private let targets: [(id: String, title: String, desc: String)] = [
        ("t9_number", "数字九宫格", "t9_number.ini"),
        ("t26_pinyin", "26 键拼音", "t26_pinyin.ini"),
        ("t9_pinyin", "9 键拼音", "t9_pinyin.ini"),
        ("t26_en", "26 键英文", "t26_en.ini")
    ]

    private func keys(for target: String) -> [String] {
        switch target {
        case "t9_number", "t9_pinyin":
            return ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
        case "t26_pinyin":
            return ["Q","W","E","R","T","Y","U","I","O","P",
                    "A","S","D","F","G","H","J","K","L","Z","X","C","V","B","N","M"]
        case "t26_en":
            return ["D", "F", "G", "H", "J", "K", "L", "X", "V", "B", "N"]
        default:
            return ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"]
        }
    }

    private var visiblePhrases: [LongPressPhrase] {
        store.config.phrases.filter { $0.target == target }
    }

    private let keyColumns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)

    var body: some View {
        List {
            Section {
                NavigationLink {
                    ColorThemeView()
                } label: {
                    Label("深浅配色 · 8 套推荐配色", systemImage: "palette")
                }
                NavigationLink {
                    ImageAssetView()
                } label: {
                    Label("图标与背景 · 内置常用图片", systemImage: "photo.on.rectangle")
                }
            } header: {
                Text("其他功能入口")
            }

            Section("目标键盘文件") {
                LazyVGrid(columns: [
                    GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)
                ], spacing: 8) {
                    ForEach(targets, id: \.id) { item in
                        Button {
                            target = item.id
                            if !keys(for: item.id).contains(newKey) {
                                newKey = keys(for: item.id).first ?? "1"
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title).font(.subheadline.weight(.semibold))
                                Text(item.desc).font(.caption2.monospaced())
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 10)
                            .background(target == item.id
                                        ? Color(hex: "#E3F7EC")
                                        : Color(.secondarySystemBackground))
                            .overlay(RoundedRectangle(cornerRadius: 8)
                                .stroke(target == item.id ? Color(hex: "#07C160") : .clear, lineWidth: 1.5))
                            .cornerRadius(8)
                        }
                        .buttonStyle(.plain)
                        .foregroundColor(target == item.id ? Color(hex: "#047842") : .primary)
                    }
                }
                Button("从当前 ini 读取已有短语") { store.loadPhrasesFromINI() }
                    .font(.subheadline)
            }

            Section("增加 / 修改短语") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("选择按键").font(.caption).foregroundColor(.secondary)
                        Spacer()
                        Text("当前：\(newKey)")
                            .font(.caption.monospaced().weight(.semibold))
                            .foregroundColor(Color(hex: "#047842"))
                    }
                    LazyVGrid(columns: keyColumns, spacing: 6) {
                        ForEach(keys(for: target), id: \.self) { key in
                            Button {
                                newKey = key
                            } label: {
                                Text(key)
                                    .font(.system(.subheadline, design: .monospaced, weight: .semibold))
                                    .frame(maxWidth: .infinity, minHeight: 34)
                                    .background(newKey == key
                                                ? Color(hex: "#07C160")
                                                : Color(hex: "#E8F7F0"))
                                    .foregroundColor(newKey == key ? .white : Color(hex: "#047842"))
                                    .cornerRadius(7)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    HStack {
                        Text("\(newKey) 键短语").font(.caption).foregroundColor(.secondary)
                        Spacer()
                        Text("写入 [KEY_\(newKey)] UPINPUT")
                            .font(.caption2.monospaced()).foregroundColor(.secondary)
                    }
                    HStack(spacing: 8) {
                        TextField("常用短语（如：手机号、地址）", text: $newPhrase)
                            .textFieldStyle(.roundedBorder)
                        Button("写入") {
                            let trimmed = newPhrase.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            store.config.phrases.removeAll {
                                $0.target == target && $0.key.uppercased() == newKey
                            }
                            store.config.phrases.append(
                                LongPressPhrase(target: target, key: newKey, phrase: trimmed)
                            )
                            store.config.save()
                            newPhrase = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(hex: "#07C160"))
                        .disabled(newPhrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("\(target).ini 已配置 \(visiblePhrases.count) 条") {
                ForEach(visiblePhrases) { item in
                    HStack {
                        Text(item.key)
                            .font(.system(.body, design: .monospaced, weight: .semibold))
                            .frame(width: 38, height: 32)
                            .background(Color(hex: "#E8F7F0"))
                            .foregroundColor(Color(hex: "#049B4C"))
                            .cornerRadius(8)
                        TextField("UPINPUT 短语内容", text: binding(for: item.id))
                    }
                }
                .onDelete { offsets in
                    let ids = offsets.map { visiblePhrases[$0].id }
                    store.config.phrases.removeAll { ids.contains($0.id) }
                    store.config.save()
                }
                if visiblePhrases.isEmpty {
                    Text("暂无自定义短语，点「从当前 ini 读取已有短语」可载入原有 UPINPUT。")
                        .font(.caption).foregroundColor(.secondary)
                }
            }

            Section {
                Text("真机样本中，长按/上滑快捷短语对应 [KEY_xxx] 下的 UPINPUT 字段（t9_number.ini 中已见「手机：139…」「收到。」等用法）。删除某条短语时，如需恢复该键原始 UPINPUT，请先点「从当前 ini 读取已有短语」，再点「还原默认」。")
                    .font(.caption).foregroundColor(.secondary)
                Text("修改 26 键字母的 UPINPUT 会覆盖原有的上滑数字/符号输入。")
                    .font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private func binding(for id: UUID) -> Binding<String> {
        Binding(
            get: { store.config.phrases.first(where: { $0.id == id })?.phrase ?? "" },
            set: { value in
                guard let idx = store.config.phrases.firstIndex(where: { $0.id == id }) else { return }
                store.config.phrases[idx].phrase = value
                store.config.save()
            }
        )
    }
}
