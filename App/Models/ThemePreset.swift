import Foundation
import SwiftUI

/// 一套键盘配色（区分浅色 / 深色），对应 style.ini 中 "浅色值,深色值" 的双值写法
struct KeyboardPalette: Codable, Equatable {
    var background: String        // 键盘底板参考色（用于 App 内预览）
    var key: String               // 普通键背景 STYLE_NORMAL.BG
    var keyHighlight: String      // 普通键按下 STYLE_NORMAL.HLBG
    var functionKey: String       // 功能键背景 STYLE_GRAY.BG
    var functionHighlight: String // 功能键按下 STYLE_GRAY.HLBG
    var accent: String            // 强调色 STYLE_GREEN.BG / STYLE_RETURN.BG
    var text: String              // 主文字与图标色 TINT
    var secondaryText: String     // 次级文字色 STINT

    var bgColor: Color { Color(hex: background) }
    var keyColor: Color { Color(hex: key) }
    var functionColor: Color { Color(hex: functionKey) }
    var accentColor: Color { Color(hex: accent) }
    var textColor: Color { Color(hex: text) }
}

/// 8 套推荐配色预设（各含浅色与深色两套）
struct ThemePreset: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let subtitle: String
    let light: KeyboardPalette
    let dark: KeyboardPalette

    static let presets: [ThemePreset] = [
        ThemePreset(
            id: "wechat_green", name: "微信原绿", subtitle: "官方默认风格还原",
            light: KeyboardPalette(background: "#D9DDE3", key: "#FFFFFF", keyHighlight: "#B7BCC4",
                                   functionKey: "#B7BCC4", functionHighlight: "#FCFCFE",
                                   accent: "#23C891", text: "#000000", secondaryText: "#000000"),
            dark: KeyboardPalette(background: "#1C1C1E", key: "#BBBBBB", keyHighlight: "#666666",
                                  functionKey: "#555555", functionHighlight: "#BBBBBB",
                                  accent: "#23C891", text: "#FEFEFE", secondaryText: "#FEFEFE")
        ),
        ThemePreset(
            id: "midnight", name: "极夜墨黑", subtitle: "低对比护眼",
            light: KeyboardPalette(background: "#E5E5EA", key: "#ECEDF0", keyHighlight: "#C7C7CC",
                                   functionKey: "#D1D1D6", functionHighlight: "#F2F2F7",
                                   accent: "#3A3A3C", text: "#1C1C1E", secondaryText: "#8E8E93"),
            dark: KeyboardPalette(background: "#0F0F12", key: "#8E8E93", keyHighlight: "#48484A",
                                  functionKey: "#3A3A3C", functionHighlight: "#636366",
                                  accent: "#8E8E93", text: "#F5F5F7", secondaryText: "#98989E")
        ),
        ThemePreset(
            id: "glacier_blue", name: "冰川蓝", subtitle: "清透 iOS 蓝",
            light: KeyboardPalette(background: "#DCEAF8", key: "#E4F1FF", keyHighlight: "#A9C8E8",
                                   functionKey: "#C6DDF3", functionHighlight: "#EDF6FF",
                                   accent: "#007AFF", text: "#142438", secondaryText: "#53749A"),
            dark: KeyboardPalette(background: "#101B2B", key: "#9AB8D8", keyHighlight: "#3C5C80",
                                  functionKey: "#2B4663", functionHighlight: "#55779C",
                                  accent: "#0A84FF", text: "#EDF4FF", secondaryText: "#8FA6C6")
        ),
        ThemePreset(
            id: "sakura_pink", name: "樱花粉", subtitle: "柔和浅粉",
            light: KeyboardPalette(background: "#F9E6EC", key: "#FFEBF1", keyHighlight: "#EFC4D2",
                                   functionKey: "#F4D4DE", functionHighlight: "#FFF3F7",
                                   accent: "#FF375F", text: "#3A1E28", secondaryText: "#9B6A7B"),
            dark: KeyboardPalette(background: "#24151D", key: "#D6A8BA", keyHighlight: "#6B3E52",
                                  functionKey: "#4A2B3B", functionHighlight: "#8A5C70",
                                  accent: "#FF6482", text: "#FFF0F5", secondaryText: "#BD95A3")
        ),
        ThemePreset(
            id: "twilight_purple", name: "暮光紫", subtitle: "温柔紫调",
            light: KeyboardPalette(background: "#ECE4F9", key: "#F0E8FF", keyHighlight: "#CDB9F0",
                                   functionKey: "#DFD1F6", functionHighlight: "#F7F2FF",
                                   accent: "#AF52DE", text: "#281C3A", secondaryText: "#7A6599"),
            dark: KeyboardPalette(background: "#1A1426", key: "#B7A3D6", keyHighlight: "#534074",
                                  functionKey: "#3A2C52", functionHighlight: "#6E598F",
                                  accent: "#BF5AF2", text: "#F5EEFF", secondaryText: "#A594BF")
        ),
        ThemePreset(
            id: "warm_amber", name: "活力橙", subtitle: "明亮活力橙",
            light: KeyboardPalette(background: "#FFE9CC", key: "#FFE0AE", keyHighlight: "#F5C070",
                                   functionKey: "#FFCA85", functionHighlight: "#FFECCD",
                                   accent: "#FF8C00", text: "#3A2208", secondaryText: "#8A5A20"),
            dark: KeyboardPalette(background: "#241709", key: "#C9955A", keyHighlight: "#6B451C",
                                  functionKey: "#4A3014", functionHighlight: "#8A5C2C",
                                  accent: "#FF9F0A", text: "#FFF3E0", secondaryText: "#C9A472")
        ),
        ThemePreset(
            id: "cream_sand", name: "奶油米白", subtitle: "纸质温润",
            light: KeyboardPalette(background: "#EFE8DA", key: "#FBF3E4", keyHighlight: "#D8CBB4",
                                   functionKey: "#E5D9C3", functionHighlight: "#FAF5EA",
                                   accent: "#B07D4F", text: "#3B3228", secondaryText: "#8A7A66"),
            dark: KeyboardPalette(background: "#201C17", key: "#C4B9A6", keyHighlight: "#574D3E",
                                  functionKey: "#3B342A", functionHighlight: "#736552",
                                  accent: "#D9A978", text: "#F7F1E6", secondaryText: "#A99B88")
        ),
        ThemePreset(
            id: "liquid_glass", name: "液态玻璃", subtitle: "半透灰蓝",
            light: KeyboardPalette(background: "#D4E0EA", key: "#E8F0F7", keyHighlight: "#AFC4D4",
                                   functionKey: "#C4D5E2", functionHighlight: "#EDF4FA",
                                   accent: "#5E7C93", text: "#22313F", secondaryText: "#627A8E"),
            dark: KeyboardPalette(background: "#141D26", key: "#A8C0D4", keyHighlight: "#40586D",
                                  functionKey: "#2B3D4E", functionHighlight: "#567188",
                                  accent: "#9CC4E4", text: "#EDF4F9", secondaryText: "#8DA3B5")
        )
    ]
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r = Double((rgb >> 16) & 0xFF) / 255.0
        let g = Double((rgb >> 8) & 0xFF) / 255.0
        let b = Double(rgb & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}
