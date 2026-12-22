import Foundation
import SwiftUI
import PhotosUI
import UIKit

enum ImageTools {
    static func loadImage(from item: PhotosPickerItem) async -> UIImage? {
        guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
        return UIImage(data: data)
    }

    /// 居中裁切为正方形并输出 PNG，用于左上角图标
    static func iconPNG(from image: UIImage, side: CGFloat = 180) -> Data? {
        render(image, squareCrop: true, maxSide: side, asPNG: true)
    }

    /// 等比缩放长边到 maxSide，保持透明通道，输出 PNG，用于键盘背景
    static func backgroundPNG(from image: UIImage, maxSide: CGFloat = 2048) -> Data? {
        render(image, squareCrop: false, maxSide: maxSide, asPNG: true)
    }

    /// 按目标文件的扩展名输出数据，避免覆盖 .jpg 资源时写入 PNG 数据
    static func prepare(from image: UIImage, targetExtension: String,
                        squareCrop: Bool, maxSide: CGFloat) -> Data? {
        let ext = targetExtension.lowercased()
        let asPNG = (ext == "png" || ext == "webp" || ext.isEmpty)
        return render(image, squareCrop: squareCrop, maxSide: maxSide, asPNG: asPNG)
    }

    private static func render(_ image: UIImage, squareCrop: Bool,
                               maxSide: CGFloat, asPNG: Bool) -> Data? {
        guard let src = image.cgImage else { return nil }
        var drawImage = image
        if squareCrop {
            let srcW = CGFloat(src.width), srcH = CGFloat(src.height)
            let s = min(srcW, srcH)
            let crop = CGRect(x: (srcW - s) / 2, y: (srcH - s) / 2, width: s, height: s)
            guard let cropped = src.cropping(to: crop) else { return nil }
            drawImage = UIImage(cgImage: cropped)
        }
        let srcW = CGFloat(drawImage.cgImage!.width)
        let srcH = CGFloat(drawImage.cgImage!.height)
        let scale = min(1.0, maxSide / max(srcW, srcH))
        let size = CGSize(width: max(1, round(srcW * scale)), height: max(1, round(srcH * scale)))
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: fmt)
        if asPNG {
            return renderer.pngData { _ in drawImage.draw(in: CGRect(origin: .zero, size: size)) }
        }
        return renderer.jpegData(withCompressionQuality: 0.92) { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            drawImage.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// 内置常用图片（随 App 打包在 BuiltinAssets 中）
    static func builtinAssets(kind: String) -> [String] {
        let prefix = kind == "icon" ? "builtin_icon_" : "builtin_bg_"
        let paths = Bundle.main.paths(forResourcesOfType: "png", inDirectory: nil)
            + Bundle.main.paths(forResourcesOfType: "png", inDirectory: "BuiltinAssets")
        return Array(Set(paths.map { ($0 as NSString).lastPathComponent }
            .filter { $0.hasPrefix(prefix) })).sorted()
    }

    static func loadBuiltin(_ name: String) -> UIImage? {
        let candidates = [
            Bundle.main.path(forResource: name, ofType: nil),
            Bundle.main.path(forResource: name, ofType: nil, inDirectory: "BuiltinAssets")
        ].compactMap { $0 }
        guard let path = candidates.first else { return nil }
        return UIImage(contentsOfFile: path)
    }

    /// 暂存到 App Documents，点「应用修改」时才写入 appex
    @discardableResult
    static func stage(_ data: Data, name: String) throws -> String {
        let url = KeyboardConfig.documentsDir.appendingPathComponent(name)
        try data.write(to: url, options: .atomic)
        return name
    }

    static func stagedImage(_ name: String?) -> UIImage? {
        guard let name else { return nil }
        return UIImage(contentsOfFile: KeyboardConfig.documentsDir.appendingPathComponent(name).path)
    }
}
