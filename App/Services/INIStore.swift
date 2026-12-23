import Foundation

/// 保留原始换行、注释与顺序的轻量 INI 编辑器。
/// 仅改写命中的 key，其余行原样写回，避免破坏 wxkb 私有格式。
struct INIDocument {
    struct Line {
        let raw: String
        let section: String?
        let key: String?
        let value: String?

        init(raw: String) {
            self.raw = raw
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.hasPrefix("["), let end = trimmed.firstIndex(of: "]") {
                let name = String(trimmed[trimmed.index(after: trimmed.startIndex)..<end])
                self.section = name.trimmingCharacters(in: .whitespaces)
                self.key = nil
                self.value = nil
            } else if !trimmed.isEmpty && !trimmed.hasPrefix(";") && !trimmed.hasPrefix("#"),
                      let eq = trimmed.firstIndex(of: "=") {
                self.section = nil
                self.key = String(trimmed[..<eq]).trimmingCharacters(in: .whitespaces)
                self.value = String(trimmed[trimmed.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            } else {
                self.section = nil
                self.key = nil
                self.value = nil
            }
        }
    }

    var lines: [Line]

    init(text: String) {
        self.lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { Line(raw: String($0).replacingOccurrences(of: "\r", with: "")) }
    }

    var sections: [String] { lines.compactMap { $0.section } }

    func hasSection(_ name: String) -> Bool { sections.contains(name) }

    func hasKey(in section: String, key: String) -> Bool {
        var current = ""
        for line in lines {
            if let s = line.section { current = s; continue }
            if current == section && line.key == key { return true }
        }
        return false
    }

    func value(in section: String, key: String) -> String? {
        var current = ""
        for line in lines {
            if let s = line.section { current = s; continue }
            if current == section && line.key == key { return line.value }
        }
        return nil
    }

    /// 按 section 列出所有 key=value（用于诊断与字段校准）
    func entries(in section: String? = nil) -> [(section: String, key: String, value: String)] {
        var current = ""
        var result: [(String, String, String)] = []
        for line in lines {
            if let s = line.section { current = s; continue }
            if let k = line.key, let v = line.value,
               (section == nil || current == section!) {
                result.append((current, k, v))
            }
        }
        return result
    }

    /// 原地修改或追加某个 key
    mutating func setValue(_ value: String, section: String, key: String) {
        var current = ""
        var targetIndex: Int? = nil
        var sectionEndIndex: Int? = nil
        for (i, line) in lines.enumerated() {
            if let s = line.section {
                if s == section { sectionEndIndex = i }
                else if sectionEndIndex != nil { break }
                current = s
                continue
            }
            guard current == section else { continue }
            if line.key == key {
                targetIndex = i
                break
            }
            sectionEndIndex = i
        }
        let newLine = Line(raw: "\(key)=\(value)")
        if let idx = targetIndex {
            lines[idx] = newLine
        } else if let idx = sectionEndIndex {
            lines.insert(newLine, at: idx + 1)
        } else {
            lines.append(Line(raw: "[\(section)]"))
            lines.append(newLine)
        }
    }

    func render() -> String {
        lines.map { $0.raw }.joined(separator: "\n") + "\n"
    }
}

/// 依据真机 style.ini / t9_number.ini / t26_pinyin.ini 样本校准的字段编解码器
enum WXKBFieldCodec {
    /// 颜色统一为 #RRGGBB，兼容样本中的 #RRGGBB / #RRGGBBAA
    static func normalizeHex(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 8 { s = String(s.prefix(6)) }
        return "#" + s.uppercased()
    }

    /// 生成 style.ini 的 "浅色,深色" 双值；深色默认追加 66（约 40% 不透明度）以透出壁纸
    static func dual(_ light: String, _ dark: String,
                     lightAlpha: String? = nil, darkAlpha: String? = "66") -> String {
        let l = normalizeHex(light) + (lightAlpha ?? "")
        let d = normalizeHex(dark) + (darkAlpha ?? "")
        return "\(l),\(d)"
    }

    /// 编码 UPINPUT 短语：含英文逗号或单引号时用单引号包裹，与样本 `[',',]` 一致
    static func encodePhrase(_ text: String) -> String {
        let needsQuote = text.contains(",") || text.contains("'") || text.hasPrefix("[")
        guard needsQuote else { return text }
        let escaped = text.replacingOccurrences(of: "'", with: "\\'")
        return "'\(escaped)'"
    }
}

/// 将配置写入插件目录中的真实 ini
enum INIStore {
    /// 真实样本中的 12 个 ini，应用配色时只改 style.ini，短语按目标文件精确写入
    static let knownINIFiles = [
        "style.ini", "t26_pinyin.ini", "t26_en.ini", "t26_wubi.ini",
        "t26_cn_symbol.ini", "t26_en_symbol.ini", "t26_inner_hw.ini",
        "t9_pinyin.ini", "t9_stroke.ini", "t9_number.ini",
        "t9_number_26.ini", "t9_inner_hw.ini"
    ]

    /// 深色键背景透明度，与官方默认 #BBBBBB66 一致
    static var darkKeyAlpha = "66"

    static func apply(config: KeyboardConfig, to pluginDir: URL) throws {
        let fm = FileManager.default

        // 1. 长按 / 上滑快捷短语 -> [KEY_xxx] UPINPUT=
        let grouped = Dictionary(grouping: config.phrases, by: { $0.fileName })
        for (fileName, items) in grouped {
            let url = pluginDir.appendingPathComponent(fileName)
            guard fm.fileExists(atPath: url.path) else { continue }
            let text = try String(contentsOf: url, encoding: .utf8)
            var doc = INIDocument(text: text)
            for item in items {
                guard doc.hasSection(item.section) else { continue }
                doc.setValue(WXKBFieldCodec.encodePhrase(item.phrase),
                             section: item.section, key: "UPINPUT")
            }
            try doc.render().write(to: url, atomically: true, encoding: .utf8)
        }

        // 2. 深浅色配色 -> style.ini
        let styleURL = pluginDir.appendingPathComponent("style.ini")
        if fm.fileExists(atPath: styleURL.path) {
            let text = try String(contentsOf: styleURL, encoding: .utf8)
            var doc = INIDocument(text: text)
            let light = config.lightPalette
            let dark = config.darkPalette
            let a = config.darkKeyAlpha.isEmpty ? "66" : config.darkKeyAlpha

            // 普通键：浅色 #FFFFFF / 深色 #BBBBBB66
            doc.setValue(WXKBFieldCodec.dual(light.key, dark.key, darkAlpha: a),
                         section: "STYLE_NORMAL", key: "BG")
            doc.setValue(WXKBFieldCodec.dual(light.keyHighlight, dark.keyHighlight, darkAlpha: a),
                         section: "STYLE_NORMAL", key: "HLBG")
            doc.setValue(WXKBFieldCodec.dual(light.text, dark.text, darkAlpha: nil),
                         section: "STYLE_NORMAL", key: "TINT")
            doc.setValue(WXKBFieldCodec.dual(light.secondaryText, dark.secondaryText,
                                             lightAlpha: "66", darkAlpha: "66"),
                         section: "STYLE_NORMAL", key: "STINT")

            // 功能键：浅色 #B7BCC4 / 深色 #55555566
            doc.setValue(WXKBFieldCodec.dual(light.functionKey, dark.functionKey, darkAlpha: a),
                         section: "STYLE_GRAY", key: "BG")
            doc.setValue(WXKBFieldCodec.dual(light.functionHighlight, dark.functionHighlight, darkAlpha: a),
                         section: "STYLE_GRAY", key: "HLBG")
            doc.setValue(WXKBFieldCodec.dual(light.text, dark.text, darkAlpha: nil),
                         section: "STYLE_GRAY", key: "TINT")

            // 绿色发送键 / 强调色：样本为单值，保持原格式不破坏解析
            doc.setValue(WXKBFieldCodec.normalizeHex(light.accent), section: "STYLE_GREEN", key: "BG")
            doc.setValue(WXKBFieldCodec.dual("#000000", "#FEFEFE", darkAlpha: nil),
                         section: "STYLE_GREEN", key: "HLTINT")
            doc.setValue("[~,'\(WXKBFieldCodec.normalizeHex(light.accent))']",
                         section: "STYLE_RETURN", key: "BG")
            doc.setValue("[~,'#FEFEFE']", section: "STYLE_RETURN", key: "TINT")
            doc.setValue(WXKBFieldCodec.dual(light.functionHighlight, dark.functionHighlight, darkAlpha: a),
                         section: "STYLE_DEL", key: "HLBG")

            // 真机 style.ini 中下列字段写死了官方灰白色，不同步会导致 Shift / 删除 / 发送
            // 等按键仍保持默认色，看起来「只改了一部分、和选项不一致」。
            let fnBG = WXKBFieldCodec.dual(light.functionKey, dark.functionKey, darkAlpha: a)
            let fnHL = WXKBFieldCodec.dual(light.functionHighlight, dark.functionHighlight, darkAlpha: a)
            let fnHLOpaque = WXKBFieldCodec.dual(light.functionHighlight, dark.functionHighlight, darkAlpha: nil)

            if doc.hasKey(in: "STYLE_RETURN", key: "HLBG") {
                doc.setValue("[~,'\(fnHL)']", section: "STYLE_RETURN", key: "HLBG")
            }
            if doc.hasKey(in: "STYLE_SHIFT", key: "BG") {
                doc.setValue("[~,'\(fnHLOpaque)','\(fnHLOpaque)','\(fnBG)','\(fnBG)','\(fnBG)']",
                             section: "STYLE_SHIFT", key: "BG")
            }
            if doc.hasKey(in: "STYLE_SHIFT", key: "HLBG") {
                doc.setValue("['\(fnBG)','\(fnHLOpaque)','\(fnHLOpaque)','\(fnHLOpaque)','\(fnHL)','\(fnHL)']",
                             section: "STYLE_SHIFT", key: "HLBG")
            }
            if doc.hasKey(in: "STYLE_SHIFT_WUBI", key: "BG") {
                doc.setValue("[~,'\(fnHL)']", section: "STYLE_SHIFT_WUBI", key: "BG")
            }
            if doc.hasKey(in: "STYLE_SHIFT_WUBI", key: "HLBG") {
                doc.setValue("[~,'\(fnBG)']", section: "STYLE_SHIFT_WUBI", key: "HLBG")
            }

            try doc.render().write(to: styleURL, atomically: true, encoding: .utf8)
        }
        // 重签统一由 TunerStore.apply() 在所有 ini 与图片写入完成后执行一次
    }

    /// 读取当前所有 UPINPUT 快捷短语，供 App 首次进入时显示真实默认值
    static func readPhrases(in pluginDir: URL) -> [LongPressPhrase] {
        var result: [LongPressPhrase] = []
        for name in ["t9_number.ini", "t26_pinyin.ini", "t9_pinyin.ini", "t26_en.ini"] {
            let url = pluginDir.appendingPathComponent(name)
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let doc = INIDocument(text: text)
            for (section, key, value) in doc.entries()
                where section.hasPrefix("KEY_") && key == "UPINPUT" && !value.isEmpty {
                let keyName = String(section.dropFirst(4))
                result.append(LongPressPhrase(target: name, key: keyName, phrase: value))
            }
        }
        return result
    }

    /// 导出诊断信息：全部 ini 内容，便于用户发回校准
    static func dumpFields(pluginDir: URL) -> String {
        var out = ""
        for url in RootFileManager.iniFiles(in: pluginDir) {
            out += "=== \(url.lastPathComponent) ===\n"
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            out += text + "\n"
        }
        return out
    }
}
