import SwiftUI

struct PhraseEditorView: View {
    @EnvironmentObject var store: TunerStore
    @State private var target = "t9_number"
    @State private var newKey = "1"
    @State private var newPhrase = ""

    private let targets = ["t9_number", "t26_pinyin", "t9_pinyin", "t26_en"]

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

    var body: some View {
        List {
            Section("目标键盘文件") {
                Picker("ini 文件", selection: $target) {
                    ForEach(targets, id: \.self) { Text($0 + ".ini").tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: target) { _ in
                    if !keys(for: target).contains(newKey) {
                        newKey = keys(for: target).first ?? "1"
                    }
                }
                Button("从当前 ini 读取已有短语") { store.loadPhrasesFromINI() }
                    .font(.subheadline)
            }

            Section("增加 / 修改短语") {
                HStack {
                    Picker("按键", selection: $newKey) {
                        ForEach(keys(for: target), id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .frame(width: 88)
                    TextField("常用短语（如：手机号、地址）", text: $newPhrase)
                }
                Button("写入 \(target).ini 的 [KEY_\(newKey)] UPINPUT") {
                    let trimmed = newPhrase.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    store.config.phrases.removeAll { $0.target == target && $0.key.uppercased() == newKey }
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
